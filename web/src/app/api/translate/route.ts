/**
 * POST /api/translate — BRIEF §2.3. Gövde `{message_id}` ya da `{rfq_id}`.
 * Kimlik: `Authorization: Bearer <supabase access token>` (uygulama) ya da oturum çerezi (web).
 * Taraf denetimi kullanıcının RLS'li istemcisiyle yapılır; çeviri karşı tarafın `profiles.locale`
 * diline (talepte: talebin dili dışındaki diller) yapılır ve service role ile `translations`'a yazılır.
 * `ANTHROPIC_API_KEY` yoksa 503 `{error:"translation_unavailable"}` — arayüz orijinali gösterir.
 */
import Anthropic from "@anthropic-ai/sdk";
import { createClient as createSupabase } from "@supabase/supabase-js";
import type { Database } from "@/lib/database.types";
import { adminClient } from "@/lib/supabase/admin";
import { SUPABASE_KEY, SUPABASE_URL } from "@/lib/supabase/env";
import { createClient as cookieClient } from "@/lib/supabase/server";
import { exceedsTranslateLimit, failureMemo, rateLimiter, translateText, TranslationError, type Lang } from "@/lib/translate";

const LANGS: Lang[] = ["es", "tr", "en"];
const isLang = (v: unknown): v is Lang => typeof v === "string" && (LANGS as string[]).includes(v);
/** Kullanıcı başına dakikada 30 çeviri isteği (süreç belleği). */
const allow = rateLimiter(30, 60_000);

/** Başarısız çeviri (truncated/refused/empty) 10 dk boyunca yeniden denenmez: modele gitmeden 422. */
const failed = failureMemo(10 * 60_000);

const json = (status: number, body: Record<string, unknown>) => Response.json(body, { status });

export async function POST(req: Request) {
  // ── kimlik ──
  const bearer = req.headers.get("authorization")?.match(/^Bearer\s+(.+)$/i)?.[1];
  const sb = bearer
    ? createSupabase<Database>(SUPABASE_URL, SUPABASE_KEY, {
        global: { headers: { Authorization: `Bearer ${bearer}` } },
        auth: { persistSession: false, autoRefreshToken: false },
      })
    : await cookieClient();
  const { data: auth } = bearer ? await sb.auth.getUser(bearer) : await sb.auth.getUser();
  const user = auth.user;
  if (!user) return json(401, { error: "not_authenticated" });
  if (!allow(user.id)) return json(429, { error: "rate_limited" });

  let body: { message_id?: unknown; rfq_id?: unknown };
  try {
    body = await req.json();
  } catch {
    return json(400, { error: "invalid_input" });
  }
  const messageId = typeof body.message_id === "string" ? body.message_id : null;
  const rfqId = typeof body.rfq_id === "string" ? body.rfq_id : null;
  if (!messageId === !rfqId) return json(400, { error: "invalid_input" });

  const apiKey = process.env.ANTHROPIC_API_KEY;
  const admin = adminClient();
  if (!apiKey || !admin) return json(503, { error: "translation_unavailable" });
  const anthropic = new Anthropic({ apiKey });
  const memoKey = messageId ? `m:${messageId}` : `r:${rfqId}`;

  try {
    if (messageId) {
      // RLS: mesajı yalnız konuşmanın tarafları görür (yok/yetkisiz ayrımı yapılmaz)
      const { data: m } = await sb
        .from("messages")
        .select("id, body, lang, translations, conversation_id, sender_id")
        .eq("id", messageId)
        .maybeSingle();
      if (!m) return json(404, { error: "not_participant" });
      if (!m.body?.trim() || !isLang(m.lang)) return json(200, { skipped: "no_text" });
      const { data: conv } = await sb
        .from("conversations")
        .select("buyer_company_id, supplier_company_id")
        .eq("id", m.conversation_id)
        .single();
      if (!conv) return json(404, { error: "not_participant" });
      // Karşı taraf: gönderenin şirketi olmayan şirket → sahibinin dili (profil RLS'i sahibe ait olduğundan service role ile)
      const { data: cos } = await admin
        .from("companies")
        .select("id, owner_id")
        .in("id", [conv.buyer_company_id, conv.supplier_company_id]);
      const senderCompany = cos?.find((c) => c.owner_id === m.sender_id)?.id;
      const other = cos?.find((c) => c.id !== senderCompany);
      const { data: prof } = other ? await admin.from("profiles").select("locale").eq("id", other.owner_id).maybeSingle() : { data: null };
      const target = isLang(prof?.locale) ? prof!.locale as Lang : m.lang === "es" ? "tr" : "es";
      const existing = (m.translations ?? {}) as Record<string, string>;
      if (target === m.lang) return json(200, { skipped: "same_language" });
      if (existing[target]) return json(200, { translations: existing, cached: true });
      if (exceedsTranslateLimit(m.body)) return json(413, { error: "text_too_long" });
      if (failed.has(memoKey)) return json(422, { error: "translation_failed", reason: "recently_failed" });
      const text = await translateText(anthropic, { text: m.body, from: m.lang, to: target });
      const translations = { ...existing, [target]: text };
      const { error } = await admin.from("messages").update({ translations }).eq("id", m.id);
      if (error) return json(500, { error: "unavailable" });
      return json(200, { translations });
    }

    // ── talep ──
    const [{ data: rfq }, { data: ctx }] = await Promise.all([
      sb.from("rfq_board").select("id, title, details, lang, translations, is_mine").eq("id", rfqId!).maybeSingle(),
      sb.rpc("my_context"),
    ]);
    if (!rfq) return json(404, { error: "rfq_not_found" });
    const kind = (ctx as { company?: { kind?: string } } | null)?.company?.kind;
    if (!rfq.is_mine && kind !== "supplier") return json(403, { error: "not_participant" });
    if (!isLang(rfq.lang)) return json(200, { skipped: "no_lang" });
    const existing = (rfq.translations ?? {}) as Record<string, { title: string; details: string }>;
    // Başarısızlık dil başına hatırlanır; başarılı hedefler (faturalanmış çeviri) her durumda yazılır —
    // eskiden bir dil düşünce diğeri de atılıyor ve 10 dk kilitleniyordu.
    const targets = LANGS.filter((l) => l !== rfq.lang && !existing[l] && !failed.has(`${memoKey}:${l}`));
    const next = { ...existing };
    if (targets.length && exceedsTranslateLimit(rfq.title, rfq.details)) return json(413, { error: "text_too_long" });
    if (!targets.length && LANGS.some((l) => l !== rfq.lang && !existing[l])) {
      return json(422, { error: "translation_failed", reason: "recently_failed" });
    }
    const done: Lang[] = [];
    let firstError: unknown = null;
    for (const to of targets) {
      try {
        const [title, details] = await Promise.all([
          translateText(anthropic, { text: rfq.title ?? "", from: rfq.lang, to }),
          rfq.details?.trim() ? translateText(anthropic, { text: rfq.details, from: rfq.lang, to }) : Promise.resolve(""),
        ]);
        next[to] = { title, details };
        done.push(to);
      } catch (e) {
        if (e instanceof TranslationError) failed.add(`${memoKey}:${to}`);
        firstError ??= e;
      }
    }
    if (done.length) {
      const { error } = await admin.from("rfqs").update({ translations: next }).eq("id", rfq.id!);
      if (error) return json(500, { error: "unavailable" });
    }
    // hiçbiri olmadıysa ilk hatayı ortak işleyiciye bırak (kısmi başarıda 200 + başarısız diller)
    if (firstError && !done.length) throw firstError;
    return json(200, { translations: next, cached: targets.length === 0, ...(firstError ? { failed: targets.filter((l) => !done.includes(l)) } : {}) });
  } catch (e) {
    if (e instanceof TranslationError) {
      // talep dalı başarısız dilleri zaten tek tek hatırladı; mesaj dalı mesaj başına
      if (messageId) failed.add(memoKey);
      return json(422, { error: "translation_failed", reason: e.reason });
    }
    // SDK hata zinciri: en özelden genele (RateLimitError, bağlantı, diğer API hataları)
    if (e instanceof Anthropic.RateLimitError) return json(503, { error: "translation_unavailable", retry: true });
    if (e instanceof Anthropic.APIConnectionError) return json(502, { error: "translation_unavailable" });
    if (e instanceof Anthropic.APIError) return json(502, { error: "translation_failed", status: e.status });
    console.error("[translate]", e);
    return json(500, { error: "unavailable" });
  }
}
