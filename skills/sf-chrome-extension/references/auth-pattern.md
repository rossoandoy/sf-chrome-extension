# Auth Pattern Reference

> **出典**: Cookie ベース認証のアプローチは [Salesforce Inspector Reloaded](https://github.com/tprouvot/Salesforce-Inspector-reloaded)（MIT License）に着想を得ています。Inspector Reloaded のソースコード（特に `addon/background.js`）が実装の参考になります。

## Cookie ベース認証の仕組み

SF にブラウザでログインすると `sid` cookie がセットされる。この値は REST API の Bearer トークンとして直接使用できる。Connected App や OAuth フローは不要。

## auth.ts のパターン

### `toApiHostname(hostname)`

Lightning / VisualForce ドメインを API 用の My Domain に変換する。

**変換ルール:**

| 入力パターン | 出力 |
|---|---|
| `foo.lightning.force.com` | `foo.my.salesforce.com` |
| `foo.sandbox.lightning.force.com` | `foo.sandbox.my.salesforce.com` |
| `foo.develop.lightning.force.com` | `foo.develop.my.salesforce.com` |
| `foo.scratch.lightning.force.com` | `foo.scratch.my.salesforce.com` |
| `foo--c.vf.force.com` | `foo.my.salesforce.com` |
| `foo--c.visualforce.com` | `foo.my.salesforce.com` |
| `foo.my.salesforce.com` | `foo.my.salesforce.com`（変換なし） |

### `getSfHost(url)`

URL から SF ホストを抽出。`.salesforce.com` / `.force.com` で終わるドメインのみ認識。

## Service Worker での sid 取得フロー

```typescript
// 1. 特定ホストの sid cookie を取得
const cookie = await chrome.cookies.get({ url: `https://${hostname}`, name: 'sid' });

// 2. 見つからない場合、全 SF ドメインの sid をスキャン
const allCookies = await chrome.cookies.getAll({ name: 'sid' });
const sfCookie = allCookies.find(c =>
  c.domain.endsWith('.salesforce.com') || c.domain.endsWith('.force.com')
);

// 3. cookie.value が Bearer トークン
return { sessionId: cookie.value, hostname: apiHost };
```

## storage.ts でのホスト永続化

`chrome.storage.local` に最後に検出された SF ホストを保存。Dashboard 起動時のフォールバックに使用。

```typescript
const STORAGE_KEYS = { LAST_HOST: 'sf_last_host' } as const;

export async function saveLastHost(hostname: string): Promise<void> {
  await chrome.storage.local.set({ [STORAGE_KEYS.LAST_HOST]: hostname });
}

export async function loadLastHost(): Promise<string | null> {
  const result = await chrome.storage.local.get(STORAGE_KEYS.LAST_HOST);
  return result[STORAGE_KEYS.LAST_HOST] ?? null;
}
```

## manifest.json の必須設定

```json
{
  "permissions": ["storage", "cookies"],
  "host_permissions": [
    "https://*.my.salesforce.com/*",
    "https://*.salesforce.com/*",
    "https://*.force.com/*",
    "https://login.salesforce.com/*",
    "https://test.salesforce.com/*"
  ]
}
```

`cookies` パーミッションと `host_permissions` の両方が必要。
