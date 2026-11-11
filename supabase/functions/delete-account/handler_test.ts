// Run with: deno test supabase/functions/delete-account/
import { assertEquals, assertNotMatch } from "jsr:@std/assert@1";
import { handle, type Deps } from "./handler.ts";

/** Deps that record what was asked, so a test can check what was (not) deleted. */
function fakeDeps(over: Partial<Deps> = {}) {
  const deleted: string[] = [];
  const deps: Deps = {
    getUserId: (token) => Promise.resolve(token === "good-token" ? "user-1" : null),
    deleteUser: (id) => {
      deleted.push(id);
      return Promise.resolve();
    },
    ...over,
  };
  return { deps, deleted };
}

const post = (headers: Record<string, string> = {}, body?: unknown) =>
  new Request("http://localhost/delete-account", {
    method: "POST",
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });

Deno.test("a valid token deletes that user and only that user", async () => {
  const { deps, deleted } = fakeDeps();
  const res = await handle(post({ Authorization: "Bearer good-token" }), deps);

  assertEquals(res.status, 200);
  assertEquals(await res.json(), { deleted: true });
  assertEquals(deleted, ["user-1"]);
});

Deno.test("an id in the body is ignored: the account comes from the token", async () => {
  const { deps, deleted } = fakeDeps();
  await handle(post({ Authorization: "Bearer good-token" }, { user_id: "someone-else", id: "someone-else" }), deps);

  assertEquals(deleted, ["user-1"]);
});

Deno.test("no Authorization header is refused and nothing is deleted", async () => {
  const { deps, deleted } = fakeDeps();
  const res = await handle(post(), deps);

  assertEquals(res.status, 401);
  assertEquals(await res.json(), { error: "unauthorized" });
  assertEquals(deleted, []);
});

Deno.test("anything but a Bearer token is refused", async () => {
  for (const header of ["good-token", "Basic good-token", "Bearer", "Bearer ", "bearer  "]) {
    const { deps, deleted } = fakeDeps();
    const res = await handle(post({ Authorization: header }), deps);
    assertEquals(res.status, 401, header);
    assertEquals(deleted, [], header);
  }
});

Deno.test("a token the auth service does not accept is refused", async () => {
  const { deps, deleted } = fakeDeps();
  const res = await handle(post({ Authorization: "Bearer expired-token" }), deps);

  assertEquals(res.status, 401);
  assertEquals(deleted, []);
});

Deno.test("the scheme name is not case sensitive", async () => {
  const { deps, deleted } = fakeDeps();
  const res = await handle(post({ Authorization: "bearer good-token" }), deps);

  assertEquals(res.status, 200);
  assertEquals(deleted, ["user-1"]);
});

Deno.test("only POST deletes", async () => {
  for (const method of ["GET", "PUT", "DELETE", "PATCH"]) {
    const { deps, deleted } = fakeDeps();
    const res = await handle(
      new Request("http://localhost/delete-account", { method, headers: { Authorization: "Bearer good-token" } }),
      deps,
    );
    assertEquals(res.status, 405, method);
    assertEquals(deleted, [], method);
  }
});

Deno.test("a failed delete says so without leaking the reason", async () => {
  const { deps } = fakeDeps({ deleteUser: () => Promise.reject(new Error("secret database detail")) });
  const res = await handle(post({ Authorization: "Bearer good-token" }), deps);
  const text = await res.text();

  assertEquals(res.status, 500);
  assertEquals(JSON.parse(text), { error: "delete_failed" });
  assertNotMatch(text, /secret/);
});

Deno.test("an auth service that cannot answer is a server error, not a refusal", async () => {
  const { deps, deleted } = fakeDeps({ getUserId: () => Promise.reject(new Error("connection refused")) });
  const res = await handle(post({ Authorization: "Bearer good-token" }), deps);

  assertEquals(res.status, 503);
  assertEquals(deleted, []);
});

Deno.test("the browser preflight is answered and carries no side effect", async () => {
  const { deps, deleted } = fakeDeps();
  const res = await handle(new Request("http://localhost/delete-account", { method: "OPTIONS" }), deps);

  assertEquals(res.status, 204);
  assertEquals(res.headers.get("Access-Control-Allow-Methods"), "POST, OPTIONS");
  assertEquals(res.headers.get("Access-Control-Allow-Headers")?.includes("authorization"), true);
  assertEquals(deleted, []);
});

Deno.test("every answer carries the CORS header so the web preview can read it", async () => {
  const { deps } = fakeDeps();
  for (const res of [await handle(post(), deps), await handle(post({ Authorization: "Bearer good-token" }), deps)]) {
    assertEquals(res.headers.get("Access-Control-Allow-Origin"), "*");
  }
});
