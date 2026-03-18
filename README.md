# sf-chrome-extension

Salesforce 用 Chrome 拡張を新規 scaffold 生成し、開発をガイドする Claude Code スキル。

## 機能

- Salesforce Inspector Reloaded 方式の cookie 認証
- REST / Tooling API によるデータ取得
- MV3 (Manifest V3) アーキテクチャ
- esbuild によるビルド
- CSV / XLSX エクスポート
- SLDS ベースの UI

## インストール

### 方法 1: install.sh（推奨）

```bash
git clone https://github.com/rossoandoy/sf-chrome-extension.git
cd sf-chrome-extension
bash install.sh
```

リポジトリからシンボリックリンクを作成するため、`git pull` するだけでスキルが更新されます。

### 方法 2: 手動コピー

```bash
git clone https://github.com/rossoandoy/sf-chrome-extension.git
cp -R sf-chrome-extension/skills/sf-chrome-extension ~/.claude/skills/
```

> **注意**: この方法ではアップデート時に再コピーが必要です。

## 使い方

Claude Code 内で以下のコマンドを実行:

```
/sf-chrome-extension
```

スキルが起動し、対話的にプロジェクト名や取得対象オブジェクトを聞かれます。scaffold が生成されたら:

```bash
cd <project-name>
npm install
npm run build
```

`dist/` に Chrome 拡張がビルドされるので、`chrome://extensions` からロードして使います。

## アンインストール

```bash
rm ~/.claude/skills/sf-chrome-extension  # シンボリックリンクの場合
# or
rm -rf ~/.claude/skills/sf-chrome-extension  # コピーの場合
```

## リポジトリ構成

```
├── README.md
├── install.sh
├── .claude-plugin/
│   └── plugin.json
└── skills/
    └── sf-chrome-extension/
        ├── SKILL.md              # スキル定義
        ├── references/           # アーキテクチャ・パターンガイド
        │   ├── architecture.md
        │   ├── auth-pattern.md
        │   ├── api-pattern.md
        │   ├── ui-pattern.md
        │   └── esbuild-config.md
        └── templates/            # scaffold テンプレート
            ├── manifest.json.template
            ├── package.json.template
            ├── tsconfig.json.template
            └── ... (全 20+ ファイル)
```

## ライセンス

MIT
