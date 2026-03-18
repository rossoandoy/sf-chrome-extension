# UI Pattern Reference

## DataTable コンポーネント

### 初期化

```typescript
import { DataTable } from './data-table';

const table = new DataTable(containerElement, {
  headers: [
    { key: 'fieldApiName', label: 'Field API Name' },
    { key: 'value', label: 'Value' },
  ],
  rows: rowMaps,       // Record<string, string>[]
  groupBy: 'objectName', // オプション: グループ化キー
});
table.render();
```

### 機能

- **ソート**: ヘッダクリックで昇順/降順トグル（▲▼アイコン表示）
- **フィルタ**: テキスト入力で全カラム横断検索
- **グループ化**: `groupBy` 指定でグループヘッダ行を挿入（行数表示付き）
- **行数表示**: フィルタ時は `"filtered / total rows"` 形式
- **インクリメンタル更新**: `table.updateRows(newRows)` で既存のソート/フィルタを維持

## Tab Container（lazy-load パターン）

### 仕組み

```typescript
// 1. コールバック登録（dashboard.ts で）
onTabFirstActivate('myCategory', () => {
  const container = document.getElementById('tab-content-myCategory')!;
  initMyCategoryTab(container);
});

// 2. タブコンテナ初期化
initTabContainer();

// 3. デフォルトタブは即座にロード
const container = document.getElementById('tab-content-defaultTab')!;
initDefaultTab(container);
```

### HTML 構造

```html
<!-- Tab Navigation -->
<ul class="slds-tabs_default__nav" role="tablist">
  <li class="slds-tabs_default__item slds-is-active" role="presentation">
    <a class="slds-tabs_default__link" role="tab" data-tab="categoryId"
       aria-selected="true">Tab Label</a>
  </li>
</ul>

<!-- Tab Content -->
<div id="tab-content-categoryId" class="slds-tabs_default__content slds-show" role="tabpanel">
</div>
```

## タブ初期化パターン

```typescript
export async function initMyTab(container: HTMLElement) {
  // 1. ローディング表示
  container.innerHTML = `
    <div class="loading-container">
      <div class="spinner"></div>
      <span id="my-loading-text">Loading...</span>
    </div>`;

  try {
    // 2. データ取得
    const { rows, errors } = await fetchMyData((msg) => {
      container.querySelector('#my-loading-text')!.textContent = msg;
    });

    // 3. 空データチェック
    if (rows.length === 0 && errors.length === 0) {
      container.innerHTML = '<div class="slds-p-around_large"><p>No data found.</p></div>';
      return;
    }

    // 4. エラーバナー表示
    container.innerHTML = '';
    if (errors.length > 0) {
      const banner = document.createElement('div');
      banner.className = 'error-banner';
      banner.innerHTML = `<strong>Errors (${errors.length}):</strong>
        <ul>${errors.map(e => `<li>${escapeHtml(e)}</li>`).join('')}</ul>`;
      container.appendChild(banner);
    }

    // 5. ツールバー（Export ボタン）
    const toolbar = document.createElement('div');
    toolbar.className = 'table-toolbar';
    toolbar.innerHTML = `
      <span></span>
      <div class="toolbar-actions">
        <button id="btn-csv-export" class="slds-button slds-button_neutral">Export CSV</button>
        <button id="btn-xlsx-export" class="slds-button slds-button_neutral">Export XLSX</button>
      </div>`;
    container.appendChild(toolbar);

    // 6. DataTable
    const tableContainer = document.createElement('div');
    container.appendChild(tableContainer);
    const table = new DataTable(tableContainer, { headers: MY_HEADERS, rows: rowMaps });
    table.render();

    // 7. Export ハンドラ
    document.getElementById('btn-csv-export')?.addEventListener('click', () => {
      downloadCsv('my_data.csv', headerKeys, csvRows);
    });
  } catch (err) {
    container.innerHTML = `<div class="error-banner">Failed: ${escapeHtml(err.message)}</div>`;
  }
}
```

## Export パターン

### CSV (UTF-8 BOM)

```typescript
downloadCsv(filename, headers, rows);
// headers: string[], rows: string[][]
// BOM (\uFEFF) + カンマ区切り + CRLF
```

### XLSX (SheetJS)

```typescript
await downloadXlsx(filename, [
  { name: 'SheetName', headers: [...], rows: [...] },
]);
// 複数シート対応、dynamic import で SheetJS をロード
```

### Export All Modal

```typescript
const modal = showExportAllModal();
await exportAll((progress) => {
  modal.update(progress);  // ExportAllProgress[] → リアルタイム進捗表示
});
modal.showComplete(hasErrors);
// 成功時は 2 秒後に自動クローズ
```

## SLDS スタイルサブセット

利用可能なクラス：

- **カード**: `.slds-card`, `.slds-card__header`, `.slds-card__body`
- **ボタン**: `.slds-button`, `.slds-button_brand`, `.slds-button_neutral`, `.slds-button_destructive`
- **入力**: `.slds-input`
- **タブ**: `.slds-tabs_default__nav`, `.slds-tabs_default__item`, `.slds-tabs_default__link`
- **バッジ**: `.slds-badge`, `.slds-badge_inverse`
- **テキスト**: `.slds-text-heading_small`, `.slds-text-body_small`
- **ユーティリティ**: `.slds-hide`, `.slds-show`, `.slds-truncate`, `.slds-m-bottom_small`, `.slds-p-around_large`
