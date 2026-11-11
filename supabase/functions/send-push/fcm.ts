// A small Firebase Cloud Messaging client: sign in to Google with the service account key, then
// send through the HTTP v1 API. Written against fetch so tests can play Google.

export interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
  token_uri?: string;
}

export interface Notification {
  title: string;
  body: string;
  /** What the app needs to open the right screen when the notification is tapped. All strings. */
  data: Record<string, string>;
}

export interface FcmClient {
  /**
   * "sent", or "unregistered" when FCM says this token no longer exists (the app was removed or
   * its data cleared), so the caller can forget it. Anything else that goes wrong throws.
   */
  send(token: string, note: Notification): Promise<"sent" | "unregistered">;
}

const SCOPE = "https://www.googleapis.com/auth/firebase.messaging";
const DEFAULT_TOKEN_URI = "https://oauth2.googleapis.com/token";
const TOKEN_LIFETIME_S = 3600;
// Ask for a new access token this long before the old one runs out.
const REFRESH_MARGIN_MS = 60_000;

const base64url = (data: ArrayBuffer | string) => {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : new Uint8Array(data);
  return btoa(String.fromCharCode(...bytes)).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
};

async function importKey(pem: string): Promise<CryptoKey> {
  const body = pem.replace(/-----(BEGIN|END) PRIVATE KEY-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(body), (c) => c.charCodeAt(0));
  return await crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
}

export function createFcmClient(opts: {
  account: ServiceAccount;
  fetch?: typeof fetch;
  now?: () => number;
  /** Where the FCM API lives. Only a local fake needs to change it. */
  apiUrl?: string;
}): FcmClient {
  const { account } = opts;
  const doFetch = opts.fetch ?? fetch;
  const now = opts.now ?? Date.now;
  const apiUrl = opts.apiUrl ?? "https://fcm.googleapis.com";
  const tokenUri = account.token_uri ?? DEFAULT_TOKEN_URI;

  let cached: { token: string; expiresAt: number } | null = null;

  async function accessToken(): Promise<string> {
    if (cached && now() < cached.expiresAt - REFRESH_MARGIN_MS) return cached.token;

    const iat = Math.floor(now() / 1000);
    const unsigned = `${base64url(JSON.stringify({ alg: "RS256", typ: "JWT" }))}.${
      base64url(JSON.stringify({ iss: account.client_email, scope: SCOPE, aud: tokenUri, iat, exp: iat + TOKEN_LIFETIME_S }))
    }`;
    const key = await importKey(account.private_key);
    const signature = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned));

    const res = await doFetch(tokenUri, {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
        assertion: `${unsigned}.${base64url(signature)}`,
      }),
    });
    // Only the status goes in the message: the answer or the request could contain secrets.
    if (!res.ok) throw new Error(`could not get an FCM access token (status ${res.status})`);
    const body = await res.json();
    cached = { token: body.access_token, expiresAt: now() + (body.expires_in ?? TOKEN_LIFETIME_S) * 1000 };
    return cached.token;
  }

  return {
    async send(token, note) {
      const res = await doFetch(`${apiUrl}/v1/projects/${account.project_id}/messages:send`, {
        method: "POST",
        headers: { "Authorization": `Bearer ${await accessToken()}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          message: {
            token,
            notification: { title: note.title, body: note.body },
            data: note.data,
            android: { priority: "HIGH" },
          },
        }),
      });
      if (res.ok) return "sent";

      const text = await res.text();
      let error: { status?: string; message?: string; details?: { errorCode?: string }[] } = {};
      try {
        error = JSON.parse(text).error ?? {};
      } catch { /* not JSON */ }

      const gone = res.status === 404 || error.details?.some((d) => d.errorCode === "UNREGISTERED") ||
        // A bad token is a 400 too, but so is a bad request of ours: only this wording means the token.
        (res.status === 400 && error.status === "INVALID_ARGUMENT" && /registration token/i.test(error.message ?? ""));
      if (gone) return "unregistered";

      if (res.status === 401) cached = null; // the access token was refused: sign in again next time
      throw new Error(`FCM send failed (status ${res.status})`);
    },
  };
}
