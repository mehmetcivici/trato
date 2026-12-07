import "server-only";
/**
 * Bildirim, hesap ve admin yöntemlerinin Supabase uygulaması (AccountMethods).
 * Kullanıcı istemcisi RLS altında çalışır; yalnız sipariş sayısı için (admin RLS'inde sipariş yok)
 * rol admin doğrulandıktan sonra service role kullanılır.
 */
import { createClient } from "@/lib/supabase/server";
import type { AccountMethods } from "../account-types";
import { DataError } from "../types";
import { toDataError, unwrap } from "./errors";
import { num, numOrNull } from "./map";

type R = Record<string, unknown>;
const db = () => createClient();

async function uid(): Promise<string> {
  const sb = await db();
  const { data } = await sb.auth.getClaims();
  const id = data?.claims.sub;
  if (!id) throw new DataError("not_authenticated");
  return id;
}

async function ctx(): Promise<{ email: string | null; profile: R | null; company: R | null }> {
  const sb = await db();
  const res = await sb.rpc("my_context");
  if (res.error) throw toDataError(res.error);
  return (res.data ?? {}) as { email: string | null; profile: R | null; company: R | null };
}

/** Güncellenen satır yoksa (RLS ya da yok) yetki hatası. */
function touched(rows: unknown[] | null) {
  if (!rows || rows.length === 0) throw new DataError("not_authenticated");
}

const str = (v: unknown) => (typeof v === "string" ? v : null);

export const accountMethods: AccountMethods = {
  async listNotifications({ limit, offset }) {
    const sb = await db();
    const [page, unread] = await Promise.all([
      sb
        .from("notifications")
        .select("id,user_id,kind,payload,read_at,created_at", { count: "exact" })
        .order("created_at", { ascending: false })
        .range(offset, offset + limit - 1),
      sb.from("notifications").select("id", { count: "exact", head: true }).is("read_at", null),
    ]);
    // Son sayfanın ötesi istenirse PostgREST 416 döner (PGRST103); bu hata değil, boş sayfadır.
    if (page.error && (page.status === 416 || page.error.code === "PGRST103")) {
      const all = await sb.from("notifications").select("id", { count: "exact", head: true });
      return { rows: [], total: all.count ?? 0, unread: unread.count ?? 0 };
    }
    if (page.error) throw toDataError(page.error);
    return {
      rows: (page.data ?? []).map((r) => ({ ...r, payload: (r.payload ?? {}) as Record<string, unknown> })),
      total: page.count ?? 0,
      unread: unread.count ?? 0,
    };
  },

  async markNotificationRead(id) {
    const sb = await db();
    unwrap(await sb.from("notifications").update({ read_at: new Date().toISOString() }).eq("id", id).is("read_at", null));
  },

  async markAllNotificationsRead() {
    const sb = await db();
    unwrap(await sb.from("notifications").update({ read_at: new Date().toISOString() }).is("read_at", null));
  },

  async getAccountDetail() {
    const sb = await db();
    const c = await ctx();
    if (!c.profile) return null;
    const p = c.profile;
    const [co, priv] = await Promise.all([
      sb.from("companies").select("*").eq("owner_id", p.id as string).maybeSingle(),
      c.company
        ? sb.from("company_private").select("tax_id,legal_name,address,verification_note,verification_request_note").eq("company_id", c.company.id as string).maybeSingle()
        : Promise.resolve({ data: null, error: null }),
    ]);
    if (co.error) throw toDataError(co.error);
    if (priv.error) throw toDataError(priv.error);
    const row = co.data as R | null;
    return {
      email: c.email,
      profile: {
        id: p.id as string,
        role: p.role as "buyer" | "supplier" | "admin",
        full_name: String(p.full_name ?? ""),
        phone: str(p.phone),
        whatsapp: str(p.whatsapp),
        locale: p.locale as "es" | "tr" | "en",
        data_saver: Boolean(p.data_saver),
        created_at: String(p.created_at),
      },
      company: row
        ? {
            id: row.id as string,
            kind: row.kind as "buyer" | "supplier",
            name: row.name as string,
            slug: row.slug as string,
            country: row.country as "TR" | "VE",
            region: str(row.region),
            city: str(row.city),
            about: (row.about ?? {}) as Record<string, string>,
            website: str(row.website),
            founded_year: numOrNull(row.founded_year),
            employees_range: str(row.employees_range),
            export_since: numOrNull(row.export_since),
            main_port: str(row.main_port),
            verification: row.verification as "none" | "pending" | "verified" | "rejected",
            verified_at: str(row.verified_at),
            verification_requested_at: str(row.verification_requested_at),
          }
        : null,
      private: priv.data
        ? {
            tax_id: str(priv.data.tax_id),
            legal_name: str(priv.data.legal_name),
            address: str(priv.data.address),
            verification_note: str(priv.data.verification_note),
            verification_request_note: str(priv.data.verification_request_note),
          }
        : null,
    };
  },

  async updateProfile(i) {
    const sb = await db();
    const id = await uid();
    const res = unwrap(await sb.from("profiles").update(i).eq("id", id).select("id"));
    touched(res);
  },

  async setDataSaver(on) {
    const sb = await db();
    const id = await uid();
    touched(unwrap(await sb.from("profiles").update({ data_saver: on }).eq("id", id).select("id")));
  },

  async updateCompany(i) {
    const sb = await db();
    const id = await uid();
    touched(unwrap(await sb.from("companies").update(i).eq("owner_id", id).select("id")));
  },

  async updateCompanyPrivate(i) {
    const sb = await db();
    const c = await ctx();
    if (!c.company) throw new DataError("not_onboarded");
    touched(unwrap(await sb.from("company_private").update(i).eq("company_id", c.company.id as string).select("company_id")));
  },

  async adminOverview() {
    const sb = await db();
    const o = unwrap(await sb.rpc("admin_overview")) as R;
    const co = (o.companies ?? {}) as R;
    const kind = (co.by_kind ?? {}) as R;
    const ver = (co.by_verification ?? {}) as R;
    const ord = (o.orders ?? {}) as R;
    return {
      buyers: num(kind.buyer),
      suppliers: num(kind.supplier),
      pending: num(ver.pending),
      products: num(o.active_products),
      open_rfqs: num(o.open_rfqs),
      orders: num(ord.total),
    };
  },

  async adminListCompanies({ status }) {
    const sb = await db();
    let q = sb.from("admin_verification_queue").select("*");
    q = status === "pending" ? q.eq("verification", "pending").order("verification_requested_at", { ascending: true }) : q.order("created_at", { ascending: false });
    const rows = unwrap(await q.limit(200)) as R[];
    return rows.map((r) => ({
      id: r.id as string,
      kind: r.kind as "buyer" | "supplier",
      name: r.name as string,
      slug: r.slug as string,
      country: r.country as "TR" | "VE",
      region: str(r.region),
      city: str(r.city),
      about: (r.about ?? {}) as Record<string, string>,
      website: str(r.website),
      founded_year: numOrNull(r.founded_year),
      employees_range: str(r.employees_range),
      export_since: numOrNull(r.export_since),
      certifications: (r.certifications ?? []) as string[],
      verification: r.verification as "none" | "pending" | "verified" | "rejected",
      verified_at: str(r.verified_at),
      verification_requested_at: str(r.verification_requested_at),
      created_at: String(r.created_at),
      legal_name: str(r.legal_name),
      tax_id: str(r.tax_id),
      address: str(r.address),
      verification_request_note: str(r.verification_request_note),
      admin_note: str(r.admin_note),
      product_count: num(r.product_count),
      active_product_count: num(r.active_product_count),
      owner_email: str(r.owner_email),
      owner_name: str(r.owner_name),
      owner_phone: str(r.owner_phone),
    }));
  },

  async requestVerification(note) {
    const sb = await db();
    unwrap(await sb.rpc("request_verification", { p_note: note ?? undefined }));
  },

  async adminSetVerification(companyId, status, note) {
    const sb = await db();
    unwrap(await sb.rpc("admin_set_verification", { p_company: companyId, p_status: status, p_note: note ?? undefined }));
  },
};
