---
name: sf-chrome-extension
description: >
  Salesforce用Chrome拡張を新規scaffold生成し、開発をガイドする。
  「SF Chrome拡張を作りたい」「Salesforce用のChrome Extensionを作って」
  「SF拡張の新プロジェクト」「Chrome拡張でSFツールを作りたい」と言われたときに起動。
  Salesforce Inspector Reloaded方式のcookie認証・REST/Tooling API・MV3アーキテクチャ。
user-invocable: true
---

# SF Chrome Extension Scaffold Generator

> **Acknowledgment**: Cookie 認証方式は [Salesforce Inspector Reloaded](https://github.com/tprouvot/Salesforce-Inspector-reloaded)（MIT License）のアプローチに着想を得ています。

Salesforce用Chrome拡張（MV3）の新規プロジェクトをscaffold生成し、開発をガイドするスキル。

## このスキルが提供するもの

1. **Scaffold生成**: cookie認証 → REST/Tooling API → タブUI → CSV/XLSXエクスポートの完全な雛形
2. **開発ガイダンス**: fetcher追加、タブ追加、エクスポート追加の定型手順
3. **トラブルシューティング**: MV3制約、認証、API呼び出しの典型的な問題と解決策

## アーキテクチャ概要

- **認証**: SF ログイン済みブラウザの `sid` cookie を Bearer トークンとして利用（Connected App 不要）
- **API**: REST API / Tooling API / SOQL / describe API で SF データを取得
- **SW**: Cookie Broker パターン — SWはcookie取得のみ、API呼び出しはDashboardから直接（`references/sw-cookie-broker.md`）
- **UI**: Popup（接続確認） → Dashboard（タブ切り替え + DataTable + エクスポート）
- **ビルド**: esbuild（service-worker=iife, content=iife, pages=esm）または Vite + CRXJS（React使用時）
- **テスト**: vitest
- **スタイル**: SLDS サブセット（esbuild） または Tailwind CSS（React + Vite）

> **React + Vite を使う場合**: `references/react-pattern.md` を参照。編集機能やマトリクスUIがある場合に推奨。

## Scaffold 生成手順

### 1. ヒアリング

ユーザーに以下を確認する：

- **プロジェクト名**: Chrome拡張の表示名（例: "SF Product Master Tool"）
- **パッケージ名**: npm パッケージ名（例: "sf-product-master-tool"）。未指定ならプロジェクト名からケバブケースで自動生成。
- **説明文**: 拡張機能の目的（例: "Salesforce product master configuration viewer"）
- **サンプルオブジェクト**: 最初のfetcherで取得するオブジェクト（例: "Account"）。未指定なら "Account" をデフォルトに。

### 2. ファイル生成

このスキルフォルダの `templates/` 内の全テンプレートファイルを読み込み、以下のプレースホルダーを置換してプロジェクトディレクトリに書き出す：

| プレースホルダー | 内容 |
|---|---|
| `{{PROJECT_NAME}}` | プロジェクト表示名 |
| `{{PACKAGE_NAME}}` | npm パッケージ名 |
| `{{DESCRIPTION}}` | 拡張機能の説明文 |
| `{{SAMPLE_OBJECT}}` | サンプル fetcher のオブジェクト名 |

テンプレートファイルの `.template` 拡張子を除去して出力する。

### 3. アイコン生成

`icons/` ディレクトリに 16x16, 48x48, 128x128 のプレースホルダーアイコンを作成する。

**デフォルト手順**: Python 標準ライブラリ（zlib + struct）で単色 PNG を3サイズ生成する（外部依存なし・動作確認済み）:

```bash
mkdir -p icons && python3 -c "
import zlib, struct
def chunk(t, d):
    return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
def png(path, size, rgb):
    raw = (b'\x00' + bytes(rgb) * size) * size
    ihdr = struct.pack('>IIBBBBB', size, size, 8, 2, 0, 0, 0)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', ihdr) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))
for s in (16, 48, 128):
    png(f'icons/icon{s}.png', s, (0, 112, 210))
"
```

Pillow がインストール済みの環境では以下でも可:

```bash
python3 -c "
from PIL import Image
for s in (16, 48, 128):
    Image.new('RGB', (s, s), (0, 112, 210)).save(f'icons/icon{s}.png')
"
```

**SVG→PNG 変換に切り替えるのは、ロゴ SVG をユーザーが提供した場合のみ**（それ以外は上記の単色 PNG で十分）。

### 4. 初期セットアップ

```bash
cd <project-dir>
npm install
npm run build
```

以下を確認する:

- ビルドが成功すること
- `dist/icons/icon16.png` / `icon48.png` / `icon128.png` が存在すること（無いとビルドは成功するが chrome://extensions での読み込みが Could not load icon で失敗する）

### 5. ユーザーへの案内

生成完了後、以下を案内する：

1. `chrome://extensions` を開く
2. 「デベロッパーモード」をON
3. 「パッケージ化されていない拡張機能を読み込む」→ `dist/` フォルダを選択
4. SF にログインした状態で拡張アイコンをクリック
5. 「Open Dashboard」でダッシュボードを開く

## 開発ガイダンス

### 新しい fetcher の追加

1. `lib/types.ts` に行データの interface を追加（例: `ProductRow`）
2. `lib/types.ts` の `ConfigCategory` union に新カテゴリを追加
3. `lib/fetchers/<name>.ts` を作成:
   - `fetch<Name>(onProgress?)` 関数をエクスポート
   - `toolingQuery()` または `soqlQuery()` でデータ取得
   - 結果を `{ rows, errors }` で返す

詳細は `references/api-pattern.md` を参照。

### 新しいタブの追加

1. `dashboard/components/<name>-tab.ts` を作成:
   - `HEADERS` 配列を定義（key + label）
   - `init<Name>Tab(container)` 関数をエクスポート
   - fetcher呼び出し → DataTable生成 → CSV/XLSXエクスポートボタン
2. `dashboard/dashboard.html` に tab nav item + tab content div を追加
3. `dashboard/dashboard.ts` に:
   - `import { onTabFirstActivate } from './components/tab-container'`（未 import の場合）
   - `import { init<Name>Tab } from './components/<name>-tab'`
   - `onTabFirstActivate('<categoryId>', () => init<Name>Tab(container))`

詳細は `references/ui-pattern.md` を参照。

### export-all への追加

1. `lib/export-all.ts` に:
   - fetcher の import を追加
   - `CATEGORY_LABELS` にラベル追加
   - `categories` 配列に追加
   - tasks 配列に async タスクを追加（fetch → headers → sheets[N]）

### テストの追加

1. `lib/<module>.test.ts` を作成
2. `import { describe, it, expect } from 'vitest'` でテスト記述
3. `npm test` で実行

## トラブルシューティング

### `sid` cookie が取れない
- `manifest.json` の `host_permissions` に対象ドメインが含まれているか確認
- `permissions` に `"cookies"` が含まれているか確認
- SF にログイン済みか確認

### 401 エラー / セッション切れ
- ブラウザで SF に再ログイン
- Lightning ドメインではなく My Domain（`*.my.salesforce.com`）を使用しているか確認

### Tooling API で取得できない項目
- REST API（`/services/data/vXX.0/query/`）にフォールバック
- `soqlQuery()` を使用する

### esbuild で `chrome` が undefined
- Service Worker / Content Script は `format: 'iife'` であること
- Pages（popup/dashboard）は `format: 'esm'` + `<script type="module">` であること

### CORS エラー
- Chrome拡張からの fetch は `host_permissions` があれば CORS 制約を受けない
- `host_permissions` にワイルドカード付きで対象ドメインを追加

### `chrome.runtime.sendMessage` のエラー
- Service Worker が停止している可能性 → MV3 ではバックグラウンドが自動停止する
- Extension context が invalidated → 拡張をリロード

### EntityDefinition / FieldDefinition のエラー
- `IsCustom` が存在しない、`queryMore()` 非対応等
- 詳細: `references/gotchas.md`

### SW内でのAPI呼び出しがタイムアウト
- Cookie Broker パターンに移行
- 詳細: `references/sw-cookie-broker.md`

> **完全なトラブルシューティング**: `references/gotchas.md` を参照
