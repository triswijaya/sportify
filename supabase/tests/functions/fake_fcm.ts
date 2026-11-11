// A stand-in for Google, for send_push.sh: the OAuth token endpoint and the FCM send endpoint.
// It remembers each send so the script can ask what was delivered.
//
//   deno run --allow-net=0.0.0.0 fake_fcm.ts <port>
//
// GET /calls lists the sends, DELETE /calls forgets them. A token that starts with "gone-" is
// answered the way FCM answers a token it no longer knows.
const port = Number(Deno.args[0] ?? 8099);
let calls: unknown[] = [];

Deno.serve({ port, hostname: "0.0.0.0", onListen: () => console.log(`fake FCM on ${port}`) }, async (req) => {
  const { pathname } = new URL(req.url);

  if (pathname === "/token" && req.method === "POST") {
    return Response.json({ access_token: "fake-access-token", expires_in: 3600 });
  }

  if (pathname === "/calls") {
    if (req.method === "DELETE") calls = [];
    return Response.json(calls);
  }

  if (pathname.endsWith("/messages:send") && req.method === "POST") {
    const body = await req.json();
    calls.push({ auth: req.headers.get("Authorization"), ...body.message });
    if (String(body.message.token).startsWith("gone-")) {
      return Response.json({ error: { status: "NOT_FOUND", details: [{ errorCode: "UNREGISTERED" }] } }, { status: 404 });
    }
    return Response.json({ name: "projects/demo/messages/1" });
  }

  return new Response("not found", { status: 404 });
});
