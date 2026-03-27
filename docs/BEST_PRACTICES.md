# ベストプラクティス

## 認証

| DO | DON'T |
|----|-------|
| `toApiHostname()` で Lightning → My Domain 変換 | Lightning ドメインのまま Cookie 取得 |
| Content Script の 2ステップ検出パターン | SW 内で `chrome.tabs.query` |
| `getAll({ name: 'sid' })` でフォールバック | 1ホストだけで Cookie 取得 |

## API 呼び出し

| DO | DON'T |
|----|-------|
| Dashboard から直接 `fetch()` | SW 内で SF API を呼ぶ |
| REST describe でフィールド一覧取得 | EntityDefinition で全件取得 |
| SOQL を専用ファイルに集約 | コンポーネント内にインラインSOQL |
| `escapeSoql()` でエスケープ | ユーザー入力を直接結合 |
| Collection API でバッチ更新 (200件/回) | 1件ずつ PATCH |

## パフォーマンス

| DO | DON'T |
|----|-------|
| オブジェクト一覧は API名のみで即表示 | 全オブジェクトを describe |
| describe はオブジェクト選択時のみ | 初回読み込みで全 describe |
| chrome.storage.local でキャッシュ | 毎回 API 呼び出し |
| TTL 付きキャッシュ (5分/30分) | 無期限キャッシュ |

## UI/UX

| DO | DON'T |
|----|-------|
| Popup は接続確認 + Dashboard 起動のみ | Popup に全機能を詰め込む |
| 書き込み操作に確認ダイアログ | ワンクリックで即保存 |
| 対象環境名を赤字で表示 | 環境名を表示しない |
| ローディング中にメッセージ表示 | スピナーだけ |
| エラーをUIに表示 | console.debug で握りつぶす |

## React 固有

| DO | DON'T |
|----|-------|
| useRef で stale closure 回避 | useCallback の deps を省略 |
| UPDATE_META で個別更新 | SET_ALL で全置換（ソート崩壊） |
| postcss.config.js を作成 | Tailwind が動かないと悩む |
| `base: "./"` を vite.config.ts に設定 | アセットパスが壊れると悩む |
