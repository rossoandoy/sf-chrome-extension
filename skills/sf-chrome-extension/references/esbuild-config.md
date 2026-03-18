# esbuild Config Reference

## 3つのビルドターゲット

### 1. Service Worker（iife）

```javascript
const serviceWorkerOptions = {
  entryPoints: ['background/service-worker.ts'],
  bundle: true,
  outdir: 'dist/background',
  outbase: 'background',
  format: 'iife',      // MV3 は ESM service worker 未サポート
  target: 'es2022',
  sourcemap: true,
  minify: !watch,
};
```

### 2. Content Script（iife）

```javascript
const contentScriptOptions = {
  entryPoints: ['content/detector.ts'],
  bundle: true,
  outdir: 'dist/content',
  outbase: 'content',
  format: 'iife',      // ページに直接注入されるため
  target: 'es2022',
  sourcemap: true,
  minify: !watch,
};
```

### 3. Pages（esm）

```javascript
const pageOptions = {
  entryPoints: ['popup/popup.ts', 'dashboard/dashboard.ts'],
  bundle: true,
  outdir: 'dist',
  format: 'esm',       // <script type="module"> で読み込み
  target: 'es2022',
  sourcemap: true,
  minify: !watch,
};
```

## Static ファイルのコピー

```javascript
const staticFiles = [
  ['manifest.json', 'dist/manifest.json'],
  ['popup/popup.html', 'dist/popup/popup.html'],
  ['popup/popup.css', 'dist/popup/popup.css'],
  ['dashboard/dashboard.html', 'dist/dashboard/dashboard.html'],
  ['dashboard/dashboard.css', 'dist/dashboard/dashboard.css'],
  ['styles/slds-subset.css', 'dist/styles/slds-subset.css'],
  ['icons', 'dist/icons'],
];
```

## Watch モード

```bash
npm run watch  # --watch フラグ付きで esbuild.config.mjs を実行
```

3つの esbuild context を並列で watch する。static ファイルは初回のみコピー。

## 注意事項

- `xlsx` パッケージは pages ビルドにバンドルされる（dynamic import で遅延ロード）
- TypeScript の `chrome` 型は `@types/chrome` で提供（`tsconfig.json` の `types: ["chrome"]`）
- `outbase` を指定すると、出力パスが `entryPoints` のディレクトリ構造を反映する
