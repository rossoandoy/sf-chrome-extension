# Architecture Reference

## 全体アーキテクチャ

```
┌─────────────────────────────────────────────────────┐
│ Chrome Browser                                       │
│                                                      │
│  ┌──────────────┐   sid cookie    ┌──────────────┐  │
│  │ SF Login Page │ ─────────────> │ Cookie Store  │  │
│  └──────────────┘                 └──────┬───────┘  │
│                                          │           │
│  ┌──────────────┐  sfDetected     ┌──────┴───────┐  │
│  │Content Script │ ────────────> │Service Worker │  │
│  │ (detector.ts) │                │ (background)  │  │
│  └──────────────┘                └──────┬───────┘  │
│                                          │           │
│  ┌──────────────┐  getSession     ┌──────┴───────┐  │
│  │    Popup      │ ────────────> │  chrome.      │  │
│  │ (popup.ts)    │ <──────────── │  runtime.     │  │
│  └──────┬───────┘  SessionInfo   │  sendMessage  │  │
│         │ Open Dashboard          └──────────────┘  │
│  ┌──────┴───────┐                                    │
│  │  Dashboard    │──── sf-api.ts ──── SF REST API   │
│  │ (タブUI)      │──── sf-api.ts ──── SF Tooling API│
│  │              │──── export.ts ──── CSV/XLSX       │
│  └──────────────┘                                    │
└─────────────────────────────────────────────────────┘
```

## MV3 制約

| レイヤー | format | 理由 |
|---|---|---|
| Service Worker | `iife` | MV3 は ESM service worker 未サポート |
| Content Script | `iife` | ページに直接注入されるため |
| Popup / Dashboard | `esm` | `<script type="module">` で読み込み可能 |

## ディレクトリ構成

```
project-root/
├── manifest.json          # MV3 マニフェスト
├── package.json           # npm 設定
├── tsconfig.json          # TypeScript 設定
├── vitest.config.ts       # テスト設定
├── esbuild.config.mjs     # ビルド設定（3ターゲット）
├── background/
│   └── service-worker.ts  # cookie 取得 + メッセージハンドラ
├── content/
│   └── detector.ts        # SF ページ検出 → background 通知
├── lib/
│   ├── auth.ts            # ドメイン変換（Lightning → My Domain）
│   ├── sf-api.ts          # REST/Tooling API クライアント
│   ├── storage.ts         # chrome.storage ラッパー
│   ├── types.ts           # 型定義
│   ├── sf-query.ts        # SOQL ビルダー/フォーマッター
│   ├── export.ts          # CSV/XLSX エクスポート
│   ├── export-all.ts      # 全カテゴリ一括エクスポート
│   └── fetchers/          # データ取得モジュール（カテゴリ別）
│       └── *.ts
├── popup/
│   ├── popup.html         # ポップアップ HTML
│   ├── popup.css          # ポップアップ スタイル
│   └── popup.ts           # 接続状態表示 + Dashboard 起動
├── dashboard/
│   ├── dashboard.html     # ダッシュボード HTML（タブ構造）
│   ├── dashboard.css      # ダッシュボード スタイル
│   ├── dashboard.ts       # エントリ（タブ登録 + 接続初期化）
│   └── components/
│       ├── tab-container.ts    # タブ切り替え + lazy-load
│       ├── data-table.ts       # 汎用テーブル（sort/filter/groupBy）
│       ├── export-all-modal.ts # 一括エクスポート進捗モーダル
│       └── *-tab.ts            # 各カテゴリのタブ UI
├── styles/
│   └── slds-subset.css    # SLDS 最小サブセット
└── icons/
    ├── icon16.png
    ├── icon48.png
    └── icon128.png
```

## ファイル間の依存関係

```
service-worker.ts
  └── lib/auth.ts, lib/storage.ts, lib/types.ts

detector.ts
  └── (standalone — chrome.runtime.sendMessage のみ)

popup.ts
  └── lib/types.ts

dashboard.ts
  ├── lib/sf-api.ts (setCurrentHost, getUserInfo)
  ├── lib/export-all.ts
  ├── lib/types.ts
  └── components/*.ts

components/*-tab.ts
  ├── lib/fetchers/*.ts
  ├── lib/export.ts
  └── components/data-table.ts

lib/fetchers/*.ts
  ├── lib/sf-api.ts (toolingQuery, soqlQuery, toolingDescribe)
  ├── lib/sf-query.ts
  └── lib/types.ts

lib/export-all.ts
  ├── lib/fetchers/*.ts
  ├── lib/export.ts
  └── lib/types.ts
```

## 認証フロー

1. ユーザーがブラウザで SF にログイン → `sid` cookie がセットされる
2. Content Script が SF ページを検出 → Service Worker に `sfDetected` メッセージ
3. Service Worker が hostname を `chrome.storage.local` に保存
4. Popup が `getStatus` → Service Worker が `sid` cookie の存在を確認
5. Dashboard が `getSession` → Service Worker が `sid` cookie の値を返す
6. `sf-api.ts` が `sid` を Bearer トークンとして API コール
