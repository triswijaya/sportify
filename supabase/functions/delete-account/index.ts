import { createClient } from "npm:@supabase/supabase-js@2.45.4";
import { handle } from "./handler.ts";

// Both values are provided by the Supabase runtime. The service key can do anything, so it stays
// in this function and is never sent to a client.
const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false, autoRefreshToken: false },
});

Deno.serve((req) =>
  handle(req, {
    async getUserId(token) {
      // Asks the auth service instead of decoding the token here, so a revoked or forged one fails.
      const { data, error } = await admin.auth.getUser(token);
      if (error && (error.status ?? 500) >= 500) throw error;
      return data.user?.id ?? null;
    },
    async deleteUser(id) {
      const { error } = await admin.auth.admin.deleteUser(id);
      if (error) throw error;
    },
  })
);
