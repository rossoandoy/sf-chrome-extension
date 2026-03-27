# Service Worker Cookie Broker パターン

## 概要

MV3 の Service Worker は30秒でタイムアウトするため、**SW内でSF APIを呼んではいけない**。SWの役割は sid Cookie の取得（Cookie Broker）のみに限定し、実際のAPI呼び出しはDashboard/拡張ページから直接行う。

## アーキテクチャ

```
┌─ Service Worker (Cookie Broker) ──────────────────┐
│  chrome.cookies.get() → sid 取得                   │
│  chrome.storage.local → lastSfHost 永続化          │
│  getSfHostFromUrl() → Lightning→MyDomain 変換      │
│                                                    │
│  ❌ fetch() で SF API を呼ばない                    │
│  ❌ enrichSession / userinfo を呼ばない             │
└───────────────────────┬────────────────────────────┘
                        │ sendMessage (sid のみ返す)
┌─ Dashboard (拡張ページ) ┴─────────────────────────┐
│  ✅ sid を Bearer トークンとして直接 fetch          │
│  ✅ query / toolingQuery / describe 全てここから     │
│  ✅ キャッシュも chrome.storage.local でここから管理  │
└────────────────────────────────────────────────────┘
```

## SW が処理するメッセージ（5つのみ）

| type | 入力 | 出力 | 用途 |
|------|------|------|------|
| `GET_SF_HOST` | `{ url }` | `{ sfHost }` | URLからAPI用ホスト名を解決 |
| `GET_SESSION` | `{ hostname }` | `{ sessionId, hostname }` | sid Cookie を取得 |
| `GET_STATUS` | なし | `{ connected, hostname }` | 接続状態チェック |
| `SF_HOST_DETECTED` | `{ sfHost, ...}` | `{ ok }` | Content Script からの通知 |
| `GET_DETECTED_OBJECT` | なし | `{ objectApiName }` | 最後に検出したオブジェクト |

## なぜこのパターンか

### 旧パターンの問題

```typescript
// ❌ SW内でAPI呼び出し → タイムアウト
async function requireSession(hostname) {
  const cookie = await getSessionCookie(hostname);
  const session = buildSession(cookie.hostname, cookie.sessionId);
  return enrichSession(session); // ← /services/oauth2/userinfo を fetch → 30秒制限
}
```

問題:
1. `enrichSession()` が `/services/oauth2/userinfo` を呼ぶ → ネットワーク遅延でタイムアウト
2. SW がアンロード → 再起動 → 中途半端な状態
3. 全API呼び出しがSW経由 → SW1つに負荷集中

### 新パターンの利点

```typescript
// ✅ Dashboard から直接 fetch
async function requireSession(hostname) {
  const result = await sendMessage({ type: 'GET_SESSION', hostname }); // SW は Cookie だけ返す
  return buildSessionFromCookie(result.hostname, result.sessionId);    // ローカルで構築
}

// Dashboard 内で直接 API 呼び出し
const result = await query(session, soql); // fetch は Dashboard のコンテキストで実行
```

利点:
1. SW は即座にレスポンス（Cookie取得は<10ms）
2. API呼び出しはDashboardページのコンテキスト → タイムアウトなし
3. SWのライフサイクルに依存しない

## 実装例

### Service Worker (background/index.ts)

```typescript
chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  handleMessage(message).then(sendResponse).catch(err => {
    sendResponse({ error: err.message, code: 'UNKNOWN' });
  });
  return true; // 非同期レスポンス
});

async function handleMessage(message) {
  switch (message.type) {
    case 'GET_SESSION':
      return handleGetSession(message.hostname);
    case 'GET_SF_HOST':
      return { sfHost: getSfHostFromUrl(message.url) };
    case 'GET_STATUS':
      return checkConnectionStatus();
    // ...
  }
}

async function handleGetSession(hostname) {
  const cookie = await chrome.cookies.get({ url: `https://${hostname}`, name: 'sid' });
  if (!cookie) {
    // フォールバック: 全SF cookieスキャン
    const all = await chrome.cookies.getAll({ name: 'sid' });
    const sf = all.find(c => c.domain.endsWith('.salesforce.com'));
    if (sf) return { sessionId: sf.value, hostname: toApiHostname(sf.domain) };
    return { error: 'sid cookie not found' };
  }
  return { sessionId: cookie.value, hostname };
}
```

### Dashboard (lib/messaging.ts)

```typescript
// SW からセッション取得
async function requireSession(hostname) {
  const result = await sendMessage({ type: 'GET_SESSION', hostname });
  return { accessToken: result.sessionId, instanceUrl: `https://${result.hostname}` };
}

// Dashboard から直接 SF API を呼び出し
export async function getPermissionSets(hostname) {
  const session = await requireSession(hostname);
  const result = await query(session, 'SELECT Id, Name FROM PermissionSet');
  return result.records;
}
```
