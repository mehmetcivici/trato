import "server-only";
import { cache } from "react";
import { cookies } from "next/headers";
import { io } from "next/cache";
import { createServerClient } from "@supabase/ssr";
import type { Database } from "@/lib/database.types";
import { SUPABASE_KEY, SUPABASE_URL } from "./env";

/**
 * Sunucu bileşeni / sunucu eylemi / route handler istemcisi (kullanıcı oturumu çerezde, RLS geçerli).
 * İstek başına bir kez oluşturulur (React cache). Sunucu bileşenlerinde çerez yazılamaz — oturum
 * yenilemesini proxy.ts yapar; eylem ve route handler'larda setAll çalışır.
 * Çerez okuduğu için çağıran bileşen bir <Suspense> içinde olmalıdır (Cache Components).
 */
export const createClient = cache(async () => {
  const jar = await cookies();
  // supabase-js oturum süresi için Date.now() okur: prerender'da askıya al (Cache Components).
  await io();
  return createServerClient<Database>(SUPABASE_URL, SUPABASE_KEY, {
    cookies: {
      getAll: () => jar.getAll(),
      setAll(toSet) {
        try {
          for (const { name, value, options } of toSet) jar.set(name, value, options);
        } catch {
          // Sunucu bileşeninde çerez yazılamaz; proxy.ts yeniler.
        }
      },
    },
  });
});

export type ServerSupabase = Awaited<ReturnType<typeof createClient>>;
