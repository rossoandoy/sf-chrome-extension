# トラブルシューティング辞典

## 接続系

### 「sid cookie が見つかりません」

**原因**: Salesforce にログインしていない、または Cookie が取れないドメイン

**解決**:
1. ブラウザで SF にログイン
2. `manifest.json` の `host_permissions` を確認:
   ```json
   "host_permissions": [
     "https://*.my.salesforce.com/*",
     "https://*.salesforce.com/*",
     "https://*.force.com/*"
   ]
   ```
3. `permissions` に `"cookies"` が含まれているか確認

### 接続が不安定（繋がったり繋がらなかったり）

**原因**: SW内でAPI呼び出ししている → 30秒タイムアウト

**解決**: Cookie Broker パターンに移行。SW は Cookie 取得のみ、API は Dashboard から直接呼ぶ。詳細: `references/sw-cookie-broker.md`

### Sandbox 環境で接続できない

**原因**: Lightning ドメイン → My Domain の変換が不足

**解決**: `toApiHostname()` を確認。`foo.sandbox.lightning.force.com` → `foo.sandbox.my.salesforce.com` に変換されていること。

## API 系

### 「No such column 'IsCustom' on entity 'EntityDefinition'」

**原因**: EntityDefinition に `IsCustom` フィールドは存在しない

**解決**: `IsCustom` を SOQL から削除。カスタム判定は API名の `__c` サフィックスで行う。

### 「EXCEEDED_ID_LIMIT: EntityDefinition does not support queryMore()」

**原因**: EntityDefinition は LIMIT なしでクエリすると全件取得 → ページネーション不可

**解決**:
- `LIMIT 2000` を付ける（ただし不完全）
- **推奨**: ObjectPermissions の `GROUP BY SobjectType` でオブジェクト一覧を取得

### 401 Unauthorized

**原因**: セッション切れ

**解決**: ブラウザで SF に再ログイン。sid Cookie は約2時間で期限切れ。

### SOQL で取得できるレコード数が少ない

**原因**: queryMore の実装漏れ

**解決**: `nextRecordsUrl` が `done: false` の間ループしてレコードを結合:
```typescript
while (!result.done && result.nextRecordsUrl) {
  result = await authenticatedGet(host, result.nextRecordsUrl);
  records.push(...result.records);
}
```

## ビルド系

### Tailwind CSS が効かない（白背景、スタイルなし）

**原因**: `postcss.config.js` が存在しない

**解決**:
```javascript
// postcss.config.js
export default {
  plugins: { tailwindcss: {}, autoprefixer: {} }
};
```

### Chrome拡張内でアセットが読み込めない（404）

**原因**: `vite.config.ts` の `base` がデフォルト (`/`)

**解決**: `base: "./"` を追加。Chrome拡張は `chrome-extension://xxx/` から配信されるため相対パスが必要。

### esbuild で `chrome` が undefined

**原因**: Service Worker / Content Script が `esm` フォーマットでビルドされている

**解決**: SW と Content Script は `format: 'iife'`、Pages は `format: 'esm'`

### 拡張更新しても変更が反映されない

**原因**: Chrome が古いビルドをキャッシュ

**解決**: `chrome://extensions` で拡張を**削除**して再読み込み（更新ボタンだけでは不十分な場合がある）

## React 系

### オブジェクト選択するとリストの並び順がジャンプ

**原因**: describe 後にラベルが更新され `SET_OBJECTS` で全置換 → 再ソート

**解決**: `UPDATE_OBJECT_META` アクションで個別フィールドのみ in-place 更新。ソートにはAPI名をセカンダリキーに使用。

### useEffect が無限ループ

**原因**: useCallback の依存配列に stale な state 参照がある

**解決**: useRef で最新値を参照するか、useEffect 内で直接 dispatch する。

### Dashboard の chrome.tabs.query が動かない

**原因**: Dashboard は chrome-extension:// ページで、tabs APIは利用可能だが popup からの呼び出しとは動作が異なる

**解決**: Popup 内で chrome.tabs.query を実行し、結果を Dashboard にURLパラメータで渡す
