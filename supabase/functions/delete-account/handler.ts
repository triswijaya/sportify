// The HTTP layer of delete-account, kept free of any Supabase import so it can be tested
// without a network. index.ts supplies the real Deps.

export interface Deps {
  /** The user id the auth service vouches for, or null when it does not accept the token. */
  getUserId(token: string): Promise<string | null>;
  deleteUser(id: string): Promise<void>;
}

// The token, not a cookie, proves who is calling, so any origin may ask (the web preview runs on
// another port). Without a valid token nothing can be deleted.
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
};

const json = (body: unknown, status: number) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

/**
 * Deletes the account of whoever sends a valid Bearer token. The account always comes from the
 * token: nothing in the body is read, so a caller can only delete themselves.
 *
 *   200 {deleted: true}   done
 *   401 unauthorized      no token, a malformed one, or one the auth service does not accept
 *   405 method_not_allowed
 *   500 delete_failed     the auth service refused to delete (reason kept in the log, not sent)
 *   503 unavailable       the auth service could not be asked
 */
export async function handle(req: Request, deps: Deps): Promise<Response> {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const token = /^bearer\s+(\S+)$/i.exec(req.headers.get("Authorization") ?? "")?.[1];
  if (!token) return json({ error: "unauthorized" }, 401);

  let id: string | null;
  try {
    id = await deps.getUserId(token);
  } catch (e) {
    console.error("could not verify the token", e);
    return json({ error: "unavailable" }, 503);
  }
  if (!id) return json({ error: "unauthorized" }, 401);

  try {
    await deps.deleteUser(id);
  } catch (e) {
    console.error("could not delete the user", e);
    return json({ error: "delete_failed" }, 500);
  }
  return json({ deleted: true }, 200);
}
