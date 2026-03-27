# Salesforce Chrome拡張 開発ガイドライン

## 対象読者

Salesforce 管理者向けの Chrome 拡張を開発するチームメンバー。

## 前提知識

- TypeScript 基礎
- Chrome 拡張 Manifest V3 の概念
- Salesforce REST API / Tooling API の基礎

## プロジェクト構成の選択

### A. esbuild + vanilla TypeScript（推奨: データ閲覧系）

- 読み取り専用のデータ表示ツール
- CSVエクスポート
- バンドルサイズが小さい (10-30KB)
- SLDS ベースの UI

### B. Vite + React + Tailwind CSS（推奨: 編集機能あり）

- データの編集・保存機能がある場合
- マトリクス/グリッド UI
- 状態管理が複雑な場合
- バンドルサイズが大きい (150KB+)

## 開発の流れ

### 1. scaffold 生成

```bash
# Claude Code 内で
/sf-chrome-extension
# → 対話的にプロジェクト名等を入力
```

### 2. ローカル開発

```bash
cd <project>
npm install
npm run build   # または npm run watch
```

### 3. Chrome にロード

1. `chrome://extensions` を開く
2. デベロッパーモード ON
3. 「パッケージ化されていない拡張機能を読み込む」→ `dist/` を選択

### 4. テスト

```bash
npm test        # watch モード
npm run test:run  # 単発実行
```

### 5. デバッグ

- **Popup**: 拡張アイコン右クリック → 「ポップアップを検証」
- **Dashboard**: 通常のDevTools (F12)
- **Service Worker**: `chrome://extensions` → 拡張の「Service Worker」リンク
- **Content Script**: SF ページのDevTools → Console (拡張のコンテキスト選択)

## アーキテクチャルール

### Service Worker は Cookie Broker のみ

```
SW の責務:
✅ chrome.cookies.get() で sid Cookie を取得
✅ chrome.storage.local で lastSfHost を管理
✅ getSfHostFromUrl() でドメイン変換

SW でやってはいけないこと:
❌ fetch() で SF API を呼ぶ（30秒タイムアウト）
❌ userinfo / enrichSession 等のAPI検証
❌ 複雑なデータ変換・キャッシュ処理
```

詳細: `references/sw-cookie-broker.md`

### 認証フロー

1. Content Script が SF ページを検出
2. `GET_SF_HOST` でURL → API用ホスト名に変換（**Lightning → My Domain 変換必須**）
3. `SF_HOST_DETECTED` でバックグラウンドに通知
4. Popup/Dashboard が `GET_SESSION` で sid Cookie を取得
5. Dashboard から直接 `fetch()` で SF API を呼ぶ

### API 呼び出し

- SOQL クエリは専用ファイルに集約（`sf-queries.ts`）
- インラインでSOQL文字列を書かない
- ユーザー入力は `escapeSoql()` で必ずエスケープ
- 自動ページネーション（`queryMore`）を実装
- EntityDefinition は LIMIT 必須（queryMore 非対応）

## コーディング規約

### TypeScript

- `any` 型の使用禁止
- `console.log` は使わない（`console.debug` を使用、本番では削除）
- エラーハンドリングは必ず行い、ユーザーに分かりやすいメッセージを表示

### Chrome 拡張固有

- `chrome.` API のみ使用（`browser.` は不使用）
- Service Worker はステートレス
- 権限は最小限（cookies, storage, activeTab）

### SF API 固有

- API バージョンは定数で管理: `SF_API_VERSION = "62.0"`
- 並列リクエストは最大5本に制限（`p-limit` 使用）
- エラーレスポンスは `SfApiError` クラスでラップ

## セキュリティ

### 書き込み操作

SF 環境に変更を加える操作は**即時反映**される。以下を必ず実装:

1. **保存確認ダイアログ**: 変更内容一覧 + 対象環境名（赤字）を表示
2. **ホスト名バリデーション**: URLパラメータの `host` が `.salesforce.com` / `.force.com` であることを確認
3. **キーボードショートカット**: `Ctrl+S` で保存、`Escape` でキャンセル

### SOQL インジェクション

```typescript
// ❌ 直接結合
`WHERE Name = '${userInput}'`

// ✅ エスケープ
`WHERE Name = '${escapeSoql(userInput)}'`
```

## チーム展開

### 配布方法

1. リポジトリを社内GitHubにホスト
2. メンバーが `npm run build` で `dist/` を生成
3. `chrome://extensions` からロード

### バージョン管理

- `manifest.json` の `version` フィールドでバージョン管理
- セマンティックバージョニング: `MAJOR.MINOR.PATCH`
- CHANGELOG.md に変更履歴を記載
