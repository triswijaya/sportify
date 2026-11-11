import { createClient } from "npm:@supabase/supabase-js@2.45.4";
import { createFcmClient, type FcmClient, type ServiceAccount } from "./fcm.ts";
import { type Deps, handle, type Kind, type Loaded } from "./handler.ts";

// Provided by the Supabase runtime. The service key can do anything, so it stays in this function.
const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false, autoRefreshToken: false },
});

// The Firebase service account key, as the JSON text Google gives out. Without it push is off, which
// is how the app runs on a laptop before a Firebase project exists.
const key = Deno.env.get("FCM_SERVICE_ACCOUNT");
const fcm: FcmClient | null = key
  ? createFcmClient({ account: JSON.parse(key) as ServiceAccount, apiUrl: Deno.env.get("FCM_API_URL") })
  : null;

// What a missing row or a failed read looks like to the handler: an exception becomes a 500.
const must = <T>(result: { data: T; error: { message: string } | null }): T => {
  if (result.error) throw new Error(result.error.message);
  return result.data;
};

async function loadMessage(kind: Kind, id: string): Promise<Loaded | null> {
  if (kind === "game_message") {
    const row = must(
      await admin
        .from("game_messages")
        .select("sender_id, body, open_play_id, profiles(display_name), open_plays(title)")
        .eq("id", id)
        .maybeSingle(),
    );
    if (!row) return null;
    const people = must(await admin.from("open_play_participants").select("profile_id").eq("open_play_id", row.open_play_id)) ?? [];
    // The relations come back as one object each (many-to-one), which the generated types do not know.
    const sender = (row.profiles as unknown as { display_name: string } | null)?.display_name ?? "Someone";
    const game = (row.open_plays as unknown as { title: string } | null)?.title ?? "Your game";
    return {
      senderId: row.sender_id,
      recipients: people.map((p) => p.profile_id).filter((p) => p !== row.sender_id),
      title: game,
      body: `${sender}: ${row.body}`,
      data: { type: "game_message", game_id: row.open_play_id },
    };
  }

  const row = must(
    await admin
      .from("messages")
      .select("sender_id, user_low, user_high, body, profiles(display_name)")
      .eq("id", id)
      .maybeSingle(),
  );
  if (!row) return null;
  const sender = (row.profiles as unknown as { display_name: string } | null)?.display_name ?? "Someone";
  return {
    senderId: row.sender_id,
    recipients: [row.sender_id === row.user_low ? row.user_high : row.user_low],
    title: sender,
    body: row.body,
    data: { type: "direct_message", sender_id: row.sender_id },
  };
}

const deps: Deps = {
  enabled: fcm !== null,

  async getUserId(token) {
    // Asks the auth service instead of decoding the token here, so a revoked or forged one fails.
    const { data, error } = await admin.auth.getUser(token);
    if (error && (error.status ?? 500) >= 500) throw error;
    return data.user?.id ?? null;
  },

  loadMessage,

  async claim(kind, id) {
    const { error } = await admin.from("push_log").insert({ kind, message_id: id });
    if (!error) return true;
    if (error.code === "23505") return false; // already there: someone pushed this message before
    throw new Error(error.message);
  },

  async unclaim(kind, id) {
    must(await admin.from("push_log").delete().eq("kind", kind).eq("message_id", id));
  },

  async tokensFor(userIds) {
    if (userIds.length === 0) return [];
    return (must(await admin.from("device_tokens").select("token").in("user_id", userIds)) ?? []).map((r) => r.token);
  },

  push: (token, note) => fcm!.send(token, note),

  async removeToken(token) {
    must(await admin.from("device_tokens").delete().eq("token", token));
  },
};

Deno.serve((req) => handle(req, deps));
