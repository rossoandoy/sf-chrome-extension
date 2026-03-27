# sf-chrome-extension

**Salesforce 導入現場の"小さな面倒"を、すぐ小ツール化するための Chrome 拡張スキル**

[![MV3](https://img.shields.io/badge/Chrome-Manifest_V3-4285F4?logo=googlechrome&logoColor=white)](https://developer.chrome.com/docs/extensions/mv3/)
[![TypeScript](https://img.shields.io/badge/TypeScript-strict-3178C6?logo=typescript&logoColor=white)](https://www.typescriptlang.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

> Claude Code スキルとして動作し、対話的に Salesforce 用 Chrome 拡張の scaffold を生成します。

---

## なぜこのスキル？

Salesforce 導入では、案件ごとに少しずつ異なる"小さな面倒"が大量に発生します。

```
「カスタム設定の棚卸しが面倒」 → カスタム設定抽出ツール を作った
「権限セットの確認が面倒」    → 権限セット管理ツール を作った
「次の案件では別の面倒が…」  → また1からツール作るのか？
```

**固定機能の個別ツールを増やすのではなく、プロジェクトごとに必要な小ツールをすぐ生成できるスキル** がこのリポジトリの目的です。

### 3 つの強み

| | 強み | 理由 |
|---|---|---|
| 1 | **作る速さ** | scaffold 生成 → `npm run build` → Chrome ロードで即動作 |
| 2 | **SF 画面に寄り添える** | Chrome 拡張なので SF を開いたまま使える。画面文脈 + API アクセス |
| 3 | **認証不要** | [Salesforce Inspector Reloaded](https://github.com/tprouvot/Salesforce-Inspector-reloaded) と同じ cookie 認証方式。Connected App 不要 |

---

## アーキテクチャ

```
┌─────────────────────────────────────────────────────────────┐
│  Chrome Browser                                              │
│                                                              │
│  ┌─── Chrome 拡張基盤 ──────────────────────────────────┐    │
│  │                                                      │    │
│  │  Content Script ──→ Service Worker ──→ Popup         │    │
│  │  (SF画面検出)       (Cookie Broker)    (接続確認)     │    │
│  │                         │                             │    │
│  │                    sid cookie                         │    │
│  │                         ↓                             │    │
│  │  Dashboard ────── SF 接続基盤 ──────── SF REST API    │    │
│  │  (メインUI)       (直接 fetch)          SF Tooling API│    │
│  │                                         describe API  │    │
│  │  ┌─ ツール実行基盤 ─┐                                │    │
│  │  │ fetcher → table  │                                │    │
│  │  │ fetcher → export │                                │    │
│  │  │ fetcher → matrix │                                │    │
│  │  └──────────────────┘                                │    │
│  └──────────────────────────────────────────────────────┘    │
│                                                              │
│  ※ Service Worker は Cookie 取得のみ（30秒タイムアウト回避）   │
│  ※ API 呼び出しは Dashboard から直接実行                       │
└─────────────────────────────────────────────────────────────┘
```

> **Cookie Broker パターン**: Service Worker の役割を sid Cookie の取得に限定し、API 呼び出しは Dashboard ページから直接行います。MV3 の 30 秒タイムアウト制約を回避する設計です。詳細: [sw-cookie-broker.md](skills/sf-chrome-extension/references/sw-cookie-broker.md)

---

## 実績 — このスキルから生まれたツール

| ツール | 用途 | リポジトリ |
|--------|------|-----------|
| **SF Custom Config Inventory** | カスタム設定・メタデータ・バリデーションルール・フロー等の棚卸し + CSV/XLSX エクスポート | [sf-custom-config-tool](https://github.com/rossoandoy/sf-custom-config-tool) |
| **SF Permission Manager** | 権限セット FLS 管理・CRUD 表示/編集・漏れ検出・差分比較 | [sf-permission-manager](https://github.com/rossoandoy/sf-permission-manager) |

---

## クイックスタート

### 1. スキルをインストール

```bash
git clone https://github.com/rossoandoy/sf-chrome-extension.git
cd sf-chrome-extension
bash install.sh
```

### 2. scaffold を生成

Claude Code 内で:

```
/sf-chrome-extension
```

対話的にプロジェクト名・取得対象オブジェクトを入力すると scaffold が生成されます。

### 3. ビルド & Chrome にロード

```bash
cd <project-name>
npm install
npm run build
```

1. `chrome://extensions` を開く
2. デベロッパーモード ON
3. 「パッケージ化されていない拡張機能を読み込む」→ `dist/` を選択
4. SF にログインした状態で拡張アイコンをクリック → Dashboard を開く

---

## Salesforce Inspector Reloaded との関係

このスキルは [**Salesforce Inspector Reloaded**](https://github.com/tprouvot/Salesforce-Inspector-reloaded)（MIT ライセンス）の技術的アプローチに着想を得ています。

### 何を借りているか

| 概念 | 説明 |
|------|------|
| **Cookie 認証方式** | ブラウザの `sid` cookie を Bearer トークンとして SF API に直接アクセス |
| **ドメイン変換ロジック** | Lightning → My Domain の hostname 変換（`toApiHostname()`） |
| **Content Script パターン** | SF ページ検出 → Service Worker への通知 |

### 何が違うか

| Salesforce Inspector Reloaded | このスキル |
|------|------|
| 完成された汎用調査ツール | **プロジェクト固有の小ツールを素早く作る基盤** |
| 1 つのツールとして配布 | scaffold 生成 → カスタマイズ → 案件向けツール化 |
| データ閲覧・編集が中心 | 権限管理・設定抽出・UAT 支援等に拡張 |

> SF Inspector Reloaded 自体も優れたツールです。汎用的な SF 調査にはそのまま使用し、案件固有のニーズにはこのスキルで専用ツールを作る、という使い分けが有効です。

---

## ドキュメント

### 開発者向け

| ドキュメント | 内容 |
|------------|------|
| [開発ガイドライン](docs/DEVELOPMENT_GUIDE.md) | プロジェクト構成選択、アーキテクチャルール、コーディング規約 |
| [ベストプラクティス](docs/BEST_PRACTICES.md) | DO / DON'T 一覧（認証・API・パフォーマンス・UI・React） |
| [トラブルシューティング](docs/TROUBLESHOOTING.md) | エラー別の原因と解決策 |
| [社内展開向け概要](docs/INTERNAL_OVERVIEW.md) | なぜメタツールか、なぜ Chrome 拡張か |

### スキル references（生成プロジェクト向け）

| ファイル | 内容 |
|---------|------|
| [architecture.md](skills/sf-chrome-extension/references/architecture.md) | アーキテクチャ全体像 |
| [sw-cookie-broker.md](skills/sf-chrome-extension/references/sw-cookie-broker.md) | SW Cookie Broker パターン |
| [auth-pattern.md](skills/sf-chrome-extension/references/auth-pattern.md) | Cookie 認証の実装パターン |
| [api-pattern.md](skills/sf-chrome-extension/references/api-pattern.md) | API 呼び出しパターン・describe API |
| [gotchas.md](skills/sf-chrome-extension/references/gotchas.md) | SF API ハマりポイント集 |
| [react-pattern.md](skills/sf-chrome-extension/references/react-pattern.md) | React + Vite + CRXJS パターン |
| [ui-pattern.md](skills/sf-chrome-extension/references/ui-pattern.md) | UI パターン（DataTable・タブ・エクスポート） |
| [esbuild-config.md](skills/sf-chrome-extension/references/esbuild-config.md) | esbuild ビルド設定 |

### プロジェクト管理

| ファイル | 役割 |
|---------|------|
| [BigPicture.md](BigPicture.md) | 北極星・Stage 定義 |
| [docs/PLAN.md](docs/PLAN.md) | 現在フェーズのマイルストーン |
| [docs/TODO.md](docs/TODO.md) | 実行タスク |
| [CHANGELOG.md](CHANGELOG.md) | 変更履歴 |

---

## リポジトリ構成

```
sf-chrome-extension/
├── README.md                  # このファイル
├── BigPicture.md              # プロダクト全体像（北極星）
├── CHANGELOG.md
├── install.sh                 # スキルインストーラ
├── scripts/
│   └── verify-scaffold.sh     # テンプレート展開 → build 検証
├── docs/
│   ├── DEVELOPMENT_GUIDE.md   # 開発ガイドライン
│   ├── BEST_PRACTICES.md      # ベストプラクティス集
│   ├── TROUBLESHOOTING.md     # トラブルシューティング辞典
│   ├── INTERNAL_OVERVIEW.md   # 社内展開向け概要
│   ├── PLAN.md / TODO.md / CHECK.md / ACT.md / KNOWLEDGE.md
├── .claude-plugin/
│   └── plugin.json
└── skills/
    └── sf-chrome-extension/
        ├── SKILL.md               # スキル定義
        ├── references/            # パターンガイド (8 files)
        └── templates/             # scaffold テンプレート (20+ files)
```

---

## アンインストール

```bash
rm ~/.claude/skills/sf-chrome-extension  # シンボリックリンクの場合
# or
rm -rf ~/.claude/skills/sf-chrome-extension  # コピーの場合
```

## 参考リンク

- [Salesforce Inspector Reloaded](https://github.com/tprouvot/Salesforce-Inspector-reloaded) — Cookie 認証方式の着想元（MIT License）
- [Chrome Extensions MV3](https://developer.chrome.com/docs/extensions/mv3/) — Manifest V3 公式ドキュメント
- [Salesforce REST API](https://developer.salesforce.com/docs/atlas.en-us.api_rest.meta/api_rest/) — SF REST API リファレンス

## ライセンス

MIT
