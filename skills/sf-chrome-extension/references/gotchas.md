# Salesforce API ハマりポイント集

sf-permission-manager 等の実開発で遭遇した問題と解決策。

## 1. EntityDefinition の罠

### IsCustom フィールドが存在しない

```sql
-- ❌ エラー: No such column 'IsCustom' on entity 'EntityDefinition'
SELECT QualifiedApiName, Label, IsCustom FROM EntityDefinition

-- ✅ IsCustom なしで取得、API名の __c サフィックスで判定
SELECT QualifiedApiName, Label, NamespacePrefix, KeyPrefix FROM EntityDefinition
```

### queryMore() 非対応

```sql
-- ❌ エラー: EntityDefinition does not support queryMore()
SELECT QualifiedApiName FROM EntityDefinition  -- 2000件超で失敗

-- ✅ LIMIT を付ける（ただし2000件以上の org では不完全）
SELECT QualifiedApiName FROM EntityDefinition LIMIT 2000

-- ✅✅ 代替: ObjectPermissions から設定済みオブジェクトのみ取得
SELECT SobjectType FROM ObjectPermissions
WHERE ParentId IN ('0PS...') GROUP BY SobjectType
```

### IsSearchable / IsQueryable も使用不可な場合がある

環境によっては Tooling API のバージョンでフィールドの有無が異なる。`WHERE` 句の前に `describe` で利用可能フィールドを確認するのが安全。

## 2. FieldDefinition の罠

### IsCustom でエラーになるケース

一部の org / API バージョンで `FieldDefinition.IsCustom` が使えない。

**代替**: REST describe API を使用
```
GET /services/data/v62.0/sobjects/{objectApiName}/describe
```
- pagination 不要（1レスポンスで全フィールド）
- `fields[].custom` で判定可能
- `fields[].type`, `fields[].label` 等すべて取得可

### フィールドの作成日・更新日

describe API では `CreatedDate` / `LastModifiedDate` が取れない。

**解決**: Tooling API の `CustomField` を使用
```sql
SELECT DeveloperName, TableEnumOrId, CreatedDate, LastModifiedDate
FROM CustomField
WHERE TableEnumOrId = 'MyObject__c'
```

`DeveloperName` は `__c` なしのAPI名。describe の `fields[].name` から `__c` を除去して照合。

## 3. Lightning ドメインと Cookie

### sid Cookie の取得先

sid Cookie は `*.my.salesforce.com` に紐付いている。Lightning ドメイン (`*.lightning.force.com`) では直接取得できない。

```typescript
// ❌ Lightning ドメインで cookie 取得 → null
chrome.cookies.get({ url: 'https://foo.lightning.force.com', name: 'sid' });

// ✅ My Domain に変換してから取得
const apiHost = toApiHostname('foo.sandbox.lightning.force.com');
// → 'foo.sandbox.my.salesforce.com'
chrome.cookies.get({ url: `https://${apiHost}`, name: 'sid' });
```

### Sandbox ドメインの変換

| 入力 | 出力 |
|------|------|
| `mycompany--uat.sandbox.lightning.force.com` | `mycompany--uat.sandbox.my.salesforce.com` |
| `mycompany.lightning.force.com` | `mycompany.my.salesforce.com` |
| `foo--c.vf.force.com` | `foo.my.salesforce.com` |

**`toApiHostname()` は必須**。Content Script の2ステップパターンで確実に変換:
1. `getSfHost` メッセージで URL → API用ホスト名を解決
2. `sfDetected` メッセージでバックグラウンドに通知

## 4. SObject Collection API

### バッチサイズ制限

```typescript
// 1回のリクエストで最大200レコード
const BATCH_SIZE = 200;
for (let i = 0; i < records.length; i += BATCH_SIZE) {
  const batch = records.slice(i, i + BATCH_SIZE);
  await fetch(`/composite/sobjects`, { method: 'PATCH', body: batch });
}
```

### ObjectPermissions の更新

FieldPermissions と同じ Collection API で更新可能:
```
PATCH /services/data/v62.0/composite/sobjects
Body: { allOrNone: false, records: [{ attributes: { type: "ObjectPermissions" }, Id: "...", PermissionsCreate: true }] }
```

## 5. SOQL インジェクション

ユーザー入力をSOQLに含める場合は必ずエスケープ:

```typescript
function escapeSoql(input: string): string {
  return input
    .replace(/\\/g, '\\\\')
    .replace(/'/g, "\\'")
    .replace(/"/g, '\\"');
}
```

## 6. Tooling API の制限

- `toolingQuery` は `queryMore()` に対応していないオブジェクトがある（EntityDefinition等）
- Tooling API のレート制限は REST API とは別カウント
- 一部のオブジェクトは Tooling API でしかアクセスできない（Flow, ValidationRule等）

## 7. org / API バージョンでフィールド有無が違う（PermissionSet.IsMuted 等）

`EntityDefinition.IsCustom`（§1）と同型の問題は他オブジェクトでも起きる。実例: `PermissionSet.IsMuted` 非対応の org で SOQL がエラーになり取得が全滅、33ファイル1341行の hotfix になった。

**対策（3点セット）:**

1. 第一手段が失敗する org を前提に設計する。relationship（`Profile.Name` 等）や新しめのフィールドを含む SOQL が失敗したら、**relationship なしの SOQL + 名前ベース判定**（例: DeveloperName の prefix / パターンで Muting 判定）へフォールバックする
2. describe API または静的カタログで利用可能フィールドを事前確認できる構造にしておく
3. **禁止フィールドが dist に混入していないことを CI スクリプトで検証**する（`scripts/assert-dist.mjs` 方式: ビルド成果物を grep し、当該フィールド名が含まれていたら CI を fail させる）

**汎用原則:** 「第一手段が失敗する org を前提に describe / 静的カタログへフォールバックし、禁止フィールド混入は CI スクリプトで検証する」

（出典: sf-permission-manager b956b7f, CHANGELOG [0.6.1]。同パターンは sf-custom-config-tool 3f11795, 45f525f でも反復）

## 8. org 間比較は論理キーで突合する

複数 org の設定を比較するツールでは、org 固有の ID（15/18桁 ID）で突合してはいけない。同じフィールドでも Sandbox ごとに ID が異なるため、Sandbox 間で同一のフィールドが「差異あり」と誤判定された実績がある。

**対策:** `DeveloperName` / `QualifiedApiName` / `Fullname` 等の**論理キー**で突合する。ID は org 内でのリンク生成等にのみ使う。

（出典: sf-custom-config-tool 9dc14e9 で発生 → b18b7b3 で修正）

## 9. scaffold 直後の頻出手戻り（React + Vite 構成）

初日の開発で立て続けに踏んだもの。scaffold 直後にまとめて確認する。

- **Dashboard が真っ白**: PostCSS 設定漏れ（Tailwind が効かない）+ Vite の base path が絶対パスで `chrome-extension://` 配下のアセット解決に失敗する。`base: './'`（相対）にする
- **API エラーが UI に出ない**: `enrichSession` 等の初期化処理をブロッキングで await していると、失敗時に UI が描画されずエラーも見えない。初期化は non-blocking にしてエラーを UI に表示する
- **React の stale closure**: `loadFieldsForObject` のようなコールバックが古い state を掴む。依存配列と `useCallback` / 関数型 setState を確認する
- **非同期 describe 後にソートが飛ぶ**: describe 完了後にラベルを差し替えると、ソート済みのテーブルが再ソートされず表示順が崩れる。ラベル更新時にソート状態を再適用する

（出典: sf-permission-manager 初日 bfabf7e, 7eeeec6, cc3d149, 87d43e4）

## 10. accessToken / sid cookie を平文で永続化しない

`accessToken` や `sid` cookie を `chrome.storage.local` に平文で永続化してはいけない（拡張の storage はディスクに平文で残る）。

**対策:** 保存が必要な場合は `chrome.storage.session` を使う（ブラウザ終了で破棄される）。基本は都度 `chrome.cookies.get()` で取得し、永続化自体を避ける。

（出典: sf-permission-manager の `.claude/rules` 間の矛盾として監査で検出。rules/chrome-extension.md が平文 local 保存を規定し、rules/sf-api.md および sf-custom-config-tool CLAUDE.md と矛盾していた）
