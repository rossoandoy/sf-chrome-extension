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
| `trg2--extuat.sandbox.lightning.force.com` | `trg2--extuat.sandbox.my.salesforce.com` |
| `mycompany.lightning.force.com` | `mycompany.my.salesforce.com` |
| `foo--c.vf.force.com` | `foo.my.salesforce.com` |

**`toApiHostname()` は必須**。Content Script の2ステップパターンで確実に変換:
1. `GET_SF_HOST` で URL → API用ホスト名を解決
2. `SF_HOST_DETECTED` でバックグラウンドに通知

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
