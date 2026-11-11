// Run with: deno test supabase/functions/send-push/
import { assert, assertEquals, assertRejects } from "jsr:@std/assert@1";
import { decodeBase64Url } from "jsr:@std/encoding@1/base64url";
import { createFcmClient, type ServiceAccount } from "./fcm.ts";

/** A real RSA key, so the signature the client makes can be checked with the public half. */
async function makeAccount() {
  const pair = await crypto.subtle.generateKey(
    { name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" },
    true,
    ["sign", "verify"],
  );
  const pkcs8 = new Uint8Array(await crypto.subtle.exportKey("pkcs8", pair.privateKey));
  const b64 = btoa(String.fromCharCode(...pkcs8)).replace(/(.{64})/g, "$1\n");
  const account: ServiceAccount = {
    project_id: "demo-project",
    client_email: "push@demo-project.iam.gserviceaccount.com",
    private_key: `-----BEGIN PRIVATE KEY-----\n${b64}\n-----END PRIVATE KEY-----\n`,
    token_uri: "https://oauth.test/token",
  };
  return { account, publicKey: pair.publicKey };
}

type Call = { url: string; init: RequestInit };

/** A fetch that plays Google: the token endpoint and the FCM send endpoint. */
function fakeGoogle(over: { send?: (call: Call) => Response; token?: (call: Call) => Response } = {}) {
  const calls: Call[] = [];
  const fetchFn = (url: string | URL | Request, init?: RequestInit) => {
    const call = { url: String(url), init: init ?? {} };
    calls.push(call);
    if (call.url === "https://oauth.test/token") {
      return Promise.resolve(
        over.token?.(call) ?? Response.json({ access_token: `access-${calls.length}`, expires_in: 3600 }),
      );
    }
    return Promise.resolve(over.send?.(call) ?? Response.json({ name: "projects/demo-project/messages/1" }));
  };
  return { calls, fetchFn: fetchFn as typeof fetch };
}

const note = { title: "Evening doubles", body: "Rani: see you at 8", data: { type: "game_message", game_id: "g1" } };

Deno.test("asks Google for a token with a correctly signed request, then sends with it", async () => {
  const { account, publicKey } = await makeAccount();
  const google = fakeGoogle();
  const fcm = createFcmClient({ account, fetch: google.fetchFn, now: () => 1_000_000 });

  assertEquals(await fcm.send("device-token", note), "sent");

  // 1. the token request
  const tokenCall = google.calls[0];
  const form = new URLSearchParams(String(tokenCall.init.body));
  assertEquals(form.get("grant_type"), "urn:ietf:params:oauth:grant-type:jwt-bearer");
  const [header, claims, signature] = form.get("assertion")!.split(".");
  assertEquals(JSON.parse(new TextDecoder().decode(decodeBase64Url(header))), { alg: "RS256", typ: "JWT" });
  const parsed = JSON.parse(new TextDecoder().decode(decodeBase64Url(claims)));
  assertEquals(parsed.iss, account.client_email);
  assertEquals(parsed.scope, "https://www.googleapis.com/auth/firebase.messaging");
  assertEquals(parsed.aud, "https://oauth.test/token");
  assertEquals(parsed.iat, 1000);
  assertEquals(parsed.exp, 1000 + 3600);
  const valid = await crypto.subtle.verify(
    "RSASSA-PKCS1-v1_5",
    publicKey,
    decodeBase64Url(signature),
    new TextEncoder().encode(`${header}.${claims}`),
  );
  assert(valid, "the signature must verify with the public key");

  // 2. the send
  const sendCall = google.calls[1];
  assertEquals(sendCall.url, "https://fcm.googleapis.com/v1/projects/demo-project/messages:send");
  assertEquals((sendCall.init.headers as Record<string, string>)["Authorization"], "Bearer access-1");
  assertEquals(JSON.parse(String(sendCall.init.body)), {
    message: {
      token: "device-token",
      notification: { title: "Evening doubles", body: "Rani: see you at 8" },
      data: { type: "game_message", game_id: "g1" },
      android: { priority: "HIGH" },
    },
  });
});

Deno.test("one access token serves many sends until it is about to expire", async () => {
  const { account } = await makeAccount();
  const google = fakeGoogle();
  let clock = 1_000_000;
  const fcm = createFcmClient({ account, fetch: google.fetchFn, now: () => clock });

  await fcm.send("t1", note);
  await fcm.send("t2", note);
  assertEquals(google.calls.filter((c) => c.url.endsWith("/token")).length, 1);

  clock += 3600 * 1000 - 30_000; // 30 s before it expires: too close, ask again
  await fcm.send("t3", note);
  assertEquals(google.calls.filter((c) => c.url.endsWith("/token")).length, 2);
});

Deno.test("a token FCM no longer knows is reported so it can be removed", async () => {
  const { account } = await makeAccount();
  for (
    const reply of [
      Response.json({ error: { status: "NOT_FOUND", details: [{ errorCode: "UNREGISTERED" }] } }, { status: 404 }),
      Response.json({ error: { status: "INVALID_ARGUMENT", message: "not a valid FCM registration token" } }, { status: 400 }),
    ]
  ) {
    const fcm = createFcmClient({ account, fetch: fakeGoogle({ send: () => reply.clone() }).fetchFn });
    assertEquals(await fcm.send("gone", note), "unregistered");
  }
});

Deno.test("other FCM failures are errors, not a reason to forget the token", async () => {
  const { account } = await makeAccount();
  for (const status of [401, 403, 429, 500, 503]) {
    const fcm = createFcmClient({ account, fetch: fakeGoogle({ send: () => new Response("busy", { status }) }).fetchFn });
    await assertRejects(() => fcm.send("t", note), Error, "FCM");
  }
});

Deno.test("a refused sign-in with Google is an error that does not leak the key", async () => {
  const { account } = await makeAccount();
  const fcm = createFcmClient({
    account,
    fetch: fakeGoogle({ token: () => Response.json({ error: "invalid_grant" }, { status: 400 }) }).fetchFn,
  });
  const err = await assertRejects(() => fcm.send("t", note), Error, "token");
  assert(!String(err.message).includes("PRIVATE KEY"));
});

Deno.test("a key that cannot be read is an error", async () => {
  const { account } = await makeAccount();
  const fcm = createFcmClient({ account: { ...account, private_key: "not a key" }, fetch: fakeGoogle().fetchFn });
  await assertRejects(() => fcm.send("t", note));
});

Deno.test("the API address can be pointed elsewhere, for a local fake", async () => {
  const { account } = await makeAccount();
  const google = fakeGoogle();
  const fcm = createFcmClient({ account, fetch: google.fetchFn, apiUrl: "http://localhost:9999" });
  await fcm.send("t", note);
  assertEquals(google.calls[1].url, "http://localhost:9999/v1/projects/demo-project/messages:send");
});
