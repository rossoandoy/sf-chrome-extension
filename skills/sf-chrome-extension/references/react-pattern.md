# React + Vite + CRXJS パターン

esbuild テンプレートの代替として、React + Tailwind CSS + Vite + CRXJS を使用するパターン。

## いつ React を選ぶか

| 基準 | esbuild (vanilla TS) | React + Vite |
|------|---------------------|--------------|
| データ表示のみ | ✅ 最適 | オーバーキル |
| 編集機能あり | 状態管理が複雑 | ✅ useReducer で管理 |
| マトリクス/グリッド UI | DOM操作が煩雑 | ✅ コンポーネント分割 |
| バンドルサイズ | 小 (10-30KB) | 大 (150KB+ React含む) |
| HMR | esbuild watch | ✅ Vite HMR |

## セットアップ

### package.json の依存関係

```json
{
  "dependencies": {
    "react": "^18.3.1",
    "react-dom": "^18.3.1"
  },
  "devDependencies": {
    "@crxjs/vite-plugin": "^2.0.0-beta.25",
    "@vitejs/plugin-react": "^4.3.1",
    "tailwindcss": "^3.4.10",
    "autoprefixer": "^10.4.20",
    "postcss": "^8.4.41",
    "vite": "^5.4.2",
    "typescript": "^5.5.4"
  }
}
```

### vite.config.ts

```typescript
import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import { crx } from "@crxjs/vite-plugin";
import manifest from "./public/manifest.json";

export default defineConfig({
  base: "./",  // ⚠️ 必須: Chrome拡張内の相対パス
  plugins: [
    react(),
    crx({ manifest }),
  ],
  build: {
    outDir: "dist",
    rollupOptions: {
      input: {
        popup: resolve(__dirname, "src/popup/index.html"),
        dashboard: resolve(__dirname, "src/dashboard/index.html"),
      },
    },
  },
});
```

### postcss.config.js（必須）

```javascript
// ⚠️ このファイルがないと Tailwind CSS が処理されない
export default {
  plugins: {
    tailwindcss: {},
    autoprefixer: {},
  },
};
```

## Popup → Dashboard パターン

Popup は接続確認のみ。メイン機能は別タブの Dashboard で提供。

### Popup (src/popup/App.tsx)

```tsx
function App() {
  // 1. chrome.tabs.query でアクティブタブURL取得
  // 2. GET_SF_HOST でホスト名解決
  // 3. GET_SESSION で sid Cookie 確認
  // 4. "Open Dashboard" ボタンで新タブ起動

  function openDashboard() {
    const url = chrome.runtime.getURL(
      `src/dashboard/index.html?host=${encodeURIComponent(hostname)}`
    );
    chrome.tabs.create({ url });
    window.close();
  }
}
```

### Dashboard (src/dashboard/App.tsx)

```tsx
function App() {
  // URLパラメータからホスト名を取得
  const params = new URLSearchParams(location.search);
  const host = params.get("host");

  // ⚠️ ホスト名のバリデーション
  if (host && !host.endsWith(".salesforce.com") && !host.endsWith(".force.com")) {
    // 不正なホスト → 拒否
  }
}
```

## 状態管理パターン

### useReducer + Context

```tsx
interface AppState {
  session: Session | null;
  connectionStatus: "disconnected" | "connecting" | "connected" | "error";
  data: SomeData[];
  loading: boolean;
  pendingChanges: Record<string, boolean>;
}

type AppAction =
  | { type: "SET_SESSION"; session: Session }
  | { type: "SET_DATA"; data: SomeData[] }
  | { type: "TOGGLE_CHANGE"; key: string; value: boolean };

// Context + Provider パターンで全コンポーネントから使用
```

## useEffect の注意点

### Stale Closure

```tsx
// ❌ state.objects が古い値を参照する可能性
const loadData = useCallback(async () => {
  const updated = state.objects.map(o => /* ... */);
  dispatch({ type: "SET_OBJECTS", objects: updated });
}, [dispatch]); // state.objects が deps に入っていない

// ✅ useRef で最新値を参照
const objectsRef = useRef(state.objects);
objectsRef.current = state.objects;

const loadData = useCallback(async () => {
  const updated = objectsRef.current.map(o => /* ... */);
}, [dispatch]);
```

### ソート安定性

```tsx
// ❌ ラベルが非同期で更新されるとリストの並び順がジャンプ
dispatch({ type: "SET_OBJECTS", objects: updatedObjects }); // 全置換 → 再ソート

// ✅ 個別フィールドのみ更新（ソートキーが変わらない）
dispatch({ type: "UPDATE_OBJECT_META", apiName, label, fieldCount }); // in-place 更新
```

## 書き込み操作の安全対策

```tsx
// 保存確認ダイアログ
<SaveConfirmDialog
  hostname={hostname}          // 対象環境を赤字で表示
  changes={changeItems}        // 変更一覧
  onConfirm={() => save()}
  onCancel={() => setShowDialog(false)}
/>
```

キーボードショートカット:
- `Ctrl+S` / `Cmd+S`: 保存確認ダイアログ表示
- `Escape`: 変更キャンセル
