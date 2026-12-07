import "server-only";
import { createClient } from "@supabase/supabase-js";
import type { Database } from "@/lib/database.types";
import { SUPABASE_URL } from "./env";

/**
 * Service role istemcisi — RLS'i aşar. YALNIZ sunucuda ve yalnız kimlik/taraf denetimi
 * kullanıcı istemcisiyle yapıldıktan sonra kullanılır (ör. /api/translate'in translations yazması).
 * Anahtar yoksa null.
 */
export function adminClient() {
  const key = process.env.SUPABASE_SECRET_KEY ?? process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!key) return null;
  return createClient<Database>(SUPABASE_URL, key, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}
