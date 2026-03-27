# API Pattern Reference

## sf-api.ts の設計

### モジュールレベル hostname 管理

```typescript
let _currentHost: string | null = null;

export function setCurrentHost(hostname: string): void {
  _currentHost = hostname;
}

function requireHost(): string {
  if (!_currentHost) throw new Error('SF host が設定されていません');
  return _currentHost;
}
```

Dashboard 初期化時に `setCurrentHost()` を呼び、以降の API コールは暗黙的にこのホストを使用する。

### authenticatedGet パターン

```typescript
async function authenticatedGet<T>(hostname: string, path: string): Promise<T> {
  const session = await getSession(hostname);  // Service Worker から sid 取得
  const url = `https://${session.hostname}${path}`;
  const response = await fetch(url, {
    headers: {
      Authorization: `Bearer ${session.sessionId}`,
      Accept: 'application/json',
    },
  });

  if (response.status === 401) {
    throw new SfApiError('セッション切れ', 401);
  }
  if (!response.ok) {
    throw new SfApiError(`API request failed: ${path}`, response.status, await response.text());
  }
  return response.json();
}
```

### toolingQuery / soqlQuery（自動ページネーション）

```typescript
export async function toolingQuery<T>(soql: string): Promise<T[]> {
  const host = requireHost();
  const encoded = encodeURIComponent(soql);
  let result = await authenticatedGet<SoqlResult<T>>(
    host,
    `/services/data/${API_VERSION}/tooling/query/?q=${encoded}`,
  );

  const records = [...result.records];
  while (!result.done && result.nextRecordsUrl) {
    result = await authenticatedGet<SoqlResult<T>>(host, result.nextRecordsUrl);
    records.push(...result.records);
  }
  return records;
}
```

`soqlQuery` は同じパターンで `/tooling/` の代わりに標準 `/query/` エンドポイントを使用。

### toolingDescribe

```typescript
export async function toolingDescribe(objectName: string): Promise<Record<string, unknown>> {
  return authenticatedGet(host, `/services/data/${API_VERSION}/tooling/sobjects/${objectName}/describe/`);
}
```

### SfApiError

```typescript
export class SfApiError extends Error {
  constructor(message: string, public status: number, public body?: string) {
    super(message);
    this.name = 'SfApiError';
  }
}
```

### API バージョン

`const API_VERSION = 'v66.0';` をモジュール定数として定義。バージョンアップ時はここだけ変更。

## Fetcher パターン

各 fetcher は以下のインターフェースに従う:

```typescript
interface FetcherResult<T> {
  rows: T[];
  errors: string[];
}

export async function fetch<Name>(
  onProgress?: (msg: string) => void,
): Promise<FetcherResult<RowType>> {
  const allRows: RowType[] = [];
  const errors: string[] = [];

  onProgress?.('Querying entities...');
  // 1. エンティティ一覧を取得
  // 2. 各エンティティのフィールド定義を取得
  // 3. SOQL でレコードを取得
  // 4. 行データにマッピング

  return { rows: allRows, errors };
}
```

## SOQL ビルダー（sf-query.ts）

- `filterFields(fieldApiNames, skipFields)`: スキップ対象フィールドを除外
- `buildCsSelect(customFieldApis)`: Custom Setting 用 SELECT リスト構築
- `buildCmdSelect(customFieldApis)`: Custom Metadata 用 SELECT リスト構築
- `formatValue(value)`: `true`→`'TRUE'`, `false`→`'FALSE'`, `null`→`''`

## REST describe API（EntityDefinition の代替）

EntityDefinition は `IsCustom` 未対応 + `queryMore()` 非対応のため、代わりに REST describe を使用:

```typescript
// フィールド一覧取得（pagination 不要、全フィールド一括）
GET /services/data/v62.0/sobjects/{objectApiName}/describe

// レスポンス
{
  "name": "Account",
  "label": "取引先",
  "fields": [
    { "name": "Name", "label": "名前", "type": "string", "custom": false },
    { "name": "MyField__c", "label": "カスタム", "type": "string", "custom": true }
  ]
}
```

## CustomField（日付情報の取得）

describe API ではフィールドの `CreatedDate` / `LastModifiedDate` が取れない。Tooling API の `CustomField` を使用:

```sql
SELECT DeveloperName, TableEnumOrId, CreatedDate, LastModifiedDate
FROM CustomField
WHERE TableEnumOrId = 'MyObject__c'
```

## API 選択ガイド

| 目的 | API | 関数 |
|---|---|---|
| EntityDefinition / FieldDefinition | Tooling API | `toolingQuery()` |
| Custom Setting レコード | REST SOQL | `soqlQuery()` |
| Custom Metadata レコード | REST SOQL | `soqlQuery()` |
| Custom Permission + PermissionSet | REST SOQL | `soqlQuery()` |
| ValidationRule / Flow | Tooling API | `toolingQuery()` |
| SObject describe | Tooling API | `toolingDescribe()` |
| ユーザー情報 | OAuth2 userinfo | `getUserInfo()` |
