import { assertEquals, assertNotMatch } from "jsr:@std/assert@1";
import { type Deps, handle, type Loaded } from "./handler.ts";

const MESSAGE_ID = "0b6b1a8e-45c1-4c58-9d0e-5f1f2f2f2f2f";

const loaded: Loaded = {
  senderId: "user-1",
  recipients: ["user-2", "user-3"],
  title: "Evening doubles",
  body: "Rani: see you at 8",
  data: { type: "game_message", game_id: "g1" },
};

/** Deps that record what happened, so a test can check what was (not) done. */
function fakeDeps(over: Partial<Deps> = {}) {
  const log = {
    loaded: [] as string[],
    claimed: [] as string[],
    unclaimed: [] as string[],
    pushed: [] as { token: string; title: string; body: string; data: Record<string, string> }[],
    removed: [] as string[],
    tokenLookups: [] as string[][],
  };
  const deps: Deps = {
    enabled: true,
    getUserId: (t) => Promise.resolve(t === "good-token" ? "user-1" : null),
    loadMessage: (kind, id) => {
      log.loaded.push(`${kind}:${id}`);
      return Promise.resolve(loaded);
    },
    claim: (kind, id) => {
      log.claimed.push(`${kind}:${id}`);
      return Promise.resolve(true);
    },
    unclaim: (kind, id) => {
      log.unclaimed.push(`${kind}:${id}`);
      return Promise.resolve();
    },
    tokensFor: (ids) => {
      log.tokenLookups.push(ids);
      return Promise.resolve(["tok-2a", "tok-2b", "tok-3"]);
    },
    push: (token, note) => {
      log.pushed.push({ token, ...note });
      return Promise.resolve("sent");
    },
    removeToken: (t) => {
      log.removed.push(t);
      return Promise.resolve();
    },
    ...over,
  };
  return { deps, log };
}

const post = (body: unknown, headers: Record<string, string> = { Authorization: "Bearer good-token" }) =>
  new Request("http://localhost/send-push", {
    method: "POST",
    headers,
    body: typeof body === "string" ? body : JSON.stringify(body),
  });

const valid = { kind: "game_message", message_id: MESSAGE_ID };

Deno.test("sends the notification to every device of every other person", async () => {
  const { deps, log } = fakeDeps();
  const res = await handle(post(valid), deps);

  assertEquals(res.status, 200);
  assertEquals(await res.json(), { sent: 3, removed: 0, failed: 0 });
  assertEquals(log.tokenLookups, [["user-2", "user-3"]]); // never the sender's own devices
  assertEquals(log.pushed.map((p) => p.token), ["tok-2a", "tok-2b", "tok-3"]);
  assertEquals(log.pushed[0].title, "Evening doubles");
  assertEquals(log.pushed[0].body, "Rani: see you at 8");
  assertEquals(log.pushed[0].data, { type: "game_message", game_id: "g1" });
});

Deno.test("a long message is cut for the notification", async () => {
  const { deps, log } = fakeDeps({
    loadMessage: () => Promise.resolve({ ...loaded, body: "x".repeat(500) }),
  });
  await handle(post(valid), deps);

  assertEquals(log.pushed[0].body.length, 120);
  assertEquals(log.pushed[0].body.endsWith("…"), true);
});

Deno.test("no token, or one the auth service does not accept, is refused before anything is read", async () => {
  const bad: Record<string, string>[] = [{}, { Authorization: "Bearer nope" }, { Authorization: "Basic good-token" }];
  for (const headers of bad) {
    const { deps, log } = fakeDeps();
    const res = await handle(post(valid, headers), deps);
    assertEquals(res.status, 401);
    assertEquals(log.loaded, []);
    assertEquals(log.pushed, []);
  }
});

Deno.test("a request that is not well formed is a 400", async () => {
  for (
    const body of [
      "not json",
      {},
      { kind: "game_message" },
      { kind: "something_else", message_id: MESSAGE_ID },
      { kind: "game_message", message_id: "not-a-uuid" },
      { kind: "game_message", message_id: 42 },
    ]
  ) {
    const { deps, log } = fakeDeps();
    const res = await handle(post(body), deps);
    assertEquals(res.status, 400, JSON.stringify(body));
    assertEquals(log.loaded, []);
  }
});

Deno.test("a message that does not exist is a 404", async () => {
  const { deps, log } = fakeDeps({ loadMessage: () => Promise.resolve(null) });
  const res = await handle(post(valid), deps);

  assertEquals(res.status, 404);
  assertEquals(log.pushed, []);
});

Deno.test("only the sender of a message can ask for it to be pushed", async () => {
  const { deps, log } = fakeDeps({ loadMessage: () => Promise.resolve({ ...loaded, senderId: "someone-else" }) });
  const res = await handle(post(valid), deps);

  assertEquals(res.status, 403);
  assertEquals(log.claimed, []);
  assertEquals(log.pushed, []);
});

Deno.test("asking twice pushes once", async () => {
  const { deps, log } = fakeDeps({ claim: () => Promise.resolve(false) });
  const res = await handle(post(valid), deps);

  assertEquals(res.status, 200);
  assertEquals(await res.json(), { sent: 0, duplicate: true });
  assertEquals(log.pushed, []);
});

Deno.test("a device FCM no longer knows is forgotten, and the rest still get theirs", async () => {
  const { deps, log } = fakeDeps({
    push: (token) => Promise.resolve(token === "tok-2a" ? "unregistered" : "sent"),
  });
  const res = await handle(post(valid), deps);

  assertEquals(await res.json(), { sent: 2, removed: 1, failed: 0 });
  assertEquals(log.removed, ["tok-2a"]);
});

Deno.test("one device failing does not stop the others, and the push counts as made", async () => {
  const { deps, log } = fakeDeps({
    push: (token) => token === "tok-2b" ? Promise.reject(new Error("FCM send failed (status 503)")) : Promise.resolve("sent"),
  });
  const res = await handle(post(valid), deps);

  assertEquals(res.status, 200);
  assertEquals(await res.json(), { sent: 2, removed: 0, failed: 1 });
  assertEquals(log.unclaimed, []); // some people were told: sending again would tell them twice
});

Deno.test("if nobody could be reached the claim is given back so a retry can work", async () => {
  const { deps, log } = fakeDeps({ push: () => Promise.reject(new Error("FCM send failed (status 503)")) });
  const res = await handle(post(valid), deps);

  assertEquals(await res.json(), { sent: 0, removed: 0, failed: 3 });
  assertEquals(log.unclaimed, [`game_message:${MESSAGE_ID}`]);
});

Deno.test("nobody to notify is not an error", async () => {
  const { deps, log } = fakeDeps({ tokensFor: () => Promise.resolve([]) });
  const res = await handle(post(valid), deps);

  assertEquals(await res.json(), { sent: 0, removed: 0, failed: 0 });
  assertEquals(log.pushed, []);
});

Deno.test("without push configured nothing is claimed or read, so it can be switched on later", async () => {
  const { deps, log } = fakeDeps({ enabled: false });
  const res = await handle(post(valid), deps);

  assertEquals(res.status, 200);
  assertEquals(await res.json(), { sent: 0, configured: false });
  assertEquals(log.loaded, []);
  assertEquals(log.claimed, []);
});

Deno.test("an auth service that cannot answer is a 503, a failing read is a 500 that leaks nothing", async () => {
  const down = fakeDeps({ getUserId: () => Promise.reject(new Error("connection refused")) });
  assertEquals((await handle(post(valid), down.deps)).status, 503);

  const broken = fakeDeps({ loadMessage: () => Promise.reject(new Error("secret database detail")) });
  const res = await handle(post(valid), broken.deps);
  const text = await res.text();
  assertEquals(res.status, 500);
  assertEquals(JSON.parse(text), { error: "push_failed" });
  assertNotMatch(text, /secret/);
});

Deno.test("only POST, and the browser preflight is answered", async () => {
  const { deps } = fakeDeps();
  const get = await handle(new Request("http://localhost/send-push", { method: "GET" }), deps);
  assertEquals(get.status, 405);

  const options = await handle(new Request("http://localhost/send-push", { method: "OPTIONS" }), deps);
  assertEquals(options.status, 204);
  assertEquals(options.headers.get("Access-Control-Allow-Origin"), "*");
});
