/**
 * POST /api/fx/refresh — BRIEF §2.3. `Authorization: Bearer ${CRON_SECRET}` zorunlu.
 * CRON_SECRET tanımsızsa uç kapalıdır (503). BCV resmi kurunu çekip service role ile `fx_rates`'e yazar.
 * Yanıt kodları: 200 yazıldı · 401 yetkisiz · 422 bozuk yanıt / makul aralık dışı · 502 kaynak erişilemez · 503 kapalı.
 */
import { adminClient } from "@/lib/supabase/admin";
import { bearerMatches, refreshFx, type FxStore } from "@/lib/fx-refresh";

const json = (status: number, body: Record<string, unknown>) => Response.json(body, { status, headers: { "Cache-Control": "no-store" } });

export async function POST(req: Request) {
  const secret = process.env.CRON_SECRET;
  if (!secret) return json(503, { error: "fx_refresh_disabled" });
  if (!(await bearerMatches(req.headers.get("authorization"), secret))) return json(401, { error: "unauthorized" });

  const admin = adminClient();
  if (!admin) return json(503, { error: "service_role_missing" });

  const store: FxStore = {
    async latest() {
      const { data, error } = await admin
        .from("fx_rates")
        .select("rate, fetched_at")
        .eq("base", "USD")
        .eq("quote", "VES")
        .order("fetched_at", { ascending: false })
        .limit(1);
      if (error) throw new Error(error.message);
      return data?.length ? { rate: Number(data[0].rate), at: String(data[0].fetched_at) } : null;
    },
    async insert(row) {
      const { error } = await admin.from("fx_rates").insert({ base: "USD", quote: "VES", rate: row.rate, source: row.source });
      if (error) throw new Error(error.message);
    },
  };
  const out = await refreshFx({ fetch, store });
  return json(out.status, out.body);
}
