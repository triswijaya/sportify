// The HTTP layer of send-push, free of any Supabase or Google import so it can be tested without a
// network. index.ts supplies the real Deps.

import type { Notification } from "./fcm.ts";

export type Kind = "game_message" | "direct_message";

/** A stored message, with everything needed to notify the people it is for. */
export interface Loaded {
  senderId: string;
  /** Who should be told: everyone who can read it except the sender. */
  recipients: string[];
  title: string;
  body: string;
  /** What the app needs to open the right chat when the notification is tapped. */
  data: Record<string, string>;
}

export interface Deps {
  /** False when no FCM key is set, as on a laptop without Firebase. */
  enabled: boolean;
  /** The user id the auth service vouches for, or null when it does not accept the token. */
  getUserId(token: string): Promise<string | null>;
  loadMessage(kind: Kind, id: string): Promise<Loaded | null>;
  /** True the first time a message is claimed. Later calls get false, so a message is pushed once. */
  claim(kind: Kind, id: string): Promise<boolean>;
  unclaim(kind: Kind, id: string): Promise<void>;
  tokensFor(userIds: string[]): Promise<string[]>;
  push(token: string, note: Notification): Promise<"sent" | "unregistered">;
  removeToken(token: string): Promise<void>;
}

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MAX_BODY = 120;

const cut = (text: string) => text.length <= MAX_BODY ? text : `${text.slice(0, MAX_BODY - 1)}…`;

/**
 * Sends the notifications for one message. The caller must be its sender, and a message is
 * pushed once however often this is asked.
 *
 *   200 {sent, removed, failed}   done (removed = devices FCM no longer knows)
 *   200 {sent: 0, duplicate}      it was already pushed
 *   200 {sent: 0, configured: false}   push is not set up here
 *   400 bad_request   401 unauthorized   403 forbidden   404 not_found   405 method_not_allowed
 *   500 push_failed   503 unavailable (the auth service could not be asked)
 */
export async function handle(req: Request, deps: Deps): Promise<Response> {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const token = /^bearer\s+(\S+)$/i.exec(req.headers.get("Authorization") ?? "")?.[1];
  if (!token) return json({ error: "unauthorized" }, 401);

  let caller: string | null;
  try {
    caller = await deps.getUserId(token);
  } catch (e) {
    console.error("could not verify the token", e);
    return json({ error: "unavailable" }, 503);
  }
  if (!caller) return json({ error: "unauthorized" }, 401);

  let input: { kind?: unknown; message_id?: unknown };
  try {
    input = await req.json();
  } catch {
    return json({ error: "bad_request" }, 400);
  }
  const { kind, message_id: id } = input ?? {};
  if ((kind !== "game_message" && kind !== "direct_message") || typeof id !== "string" || !UUID.test(id)) {
    return json({ error: "bad_request" }, 400);
  }

  if (!deps.enabled) return json({ sent: 0, configured: false });

  try {
    const message = await deps.loadMessage(kind, id);
    if (!message) return json({ error: "not_found" }, 404);
    if (message.senderId !== caller) return json({ error: "forbidden" }, 403);

    if (!await deps.claim(kind, id)) return json({ sent: 0, duplicate: true });

    const note: Notification = { title: message.title, body: cut(message.body), data: message.data };
    let sent = 0, removed = 0, failed = 0;
    for (const device of await deps.tokensFor(message.recipients)) {
      try {
        if (await deps.push(device, note) === "sent") {
          sent++;
        } else {
          removed++;
          await deps.removeToken(device);
        }
      } catch (e) {
        failed++;
        console.error("could not push to a device", e);
      }
    }

    // Nobody was told and something failed: give the claim back so asking again can work.
    // If some were told, sending again would tell them twice, so the claim stays.
    if (sent === 0 && failed > 0) await deps.unclaim(kind, id);
    return json({ sent, removed, failed });
  } catch (e) {
    console.error("could not send the push", e);
    return json({ error: "push_failed" }, 500);
  }
}
