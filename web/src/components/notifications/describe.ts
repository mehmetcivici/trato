import type { NotificationRow } from "@/data/account-types";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { fmt } from "@/i18n/format";
import { fill } from "@/i18n/l10n";

export type NotifIcon = "quote" | "order" | "payment" | "generic";
export type NotifView = { icon: NotifIcon; title: string; body: string; href: string | null };
export type NotifText = Pick<Dict, "notif" | "order">;

const str = (p: Record<string, unknown>, k: string): string | null => {
  const v = p[k];
  return typeof v === "string" && v.trim() !== "" ? v : null;
};
const amount = (p: Record<string, unknown>, k: string): number | null => {
  const v = p[k];
  const n = typeof v === "number" ? v : typeof v === "string" ? Number(v) : NaN;
  return Number.isFinite(n) ? n : null;
};

/**
 * Bildirim → başlık, gövde, hedef bağlantı. `payload` alanları türe göre değişir (backend.md);
 * eksik alan metni bozmaz: ilgili parça atlanır ya da alan içermeyen sürüm seçilir.
 */
export function describeNotification(n: NotificationRow, lang: Lang, t: NotifText): NotifView {
  const base = `/${lang}`;
  const p = n.payload ?? {};
  const f = fmt(lang);
  const k = t.notif.kinds;
  const total = amount(p, "total_usd");
  const conv = str(p, "conversation_id");
  const orderId = str(p, "order_id");
  const number = str(p, "order_number") ?? str(p, "number");
  const chat = conv ? `${base}/mensajes/${conv}` : `${base}/mensajes`;
  const order = orderId ? `${base}/pedidos/${orderId}` : `${base}/pedidos`;
  const statusLabel = (s: string | null) => (s ? ((t.order.status as Record<string, string>)[s] ?? s) : null);

  switch (n.kind) {
    case "quote_received":
    case "rfq_quote": {
      const x = k[n.kind];
      const name = str(p, "supplier_name") ?? str(p, "counterparty_name");
      return {
        icon: "quote",
        title: name ? fill(x.titleNamed, { name }) : x.title,
        body: total != null ? fill(x.bodyTotal, { total: f.usd(total) }) : x.body,
        href: chat,
      };
    }
    case "quote_accepted":
    case "quote_declined": {
      const x = k[n.kind];
      return {
        icon: "quote",
        title: x.title,
        body: total != null ? fill(x.bodyTotal, { total: f.usd(total) }) : x.body,
        href: n.kind === "quote_accepted" && orderId ? order : chat,
      };
    }
    case "order_status": {
      const x = k.order_status;
      const status = statusLabel(str(p, "status"));
      const from = statusLabel(str(p, "previous_status"));
      return {
        icon: "order",
        title: number && status ? fill(x.titleNamed, { number, status }) : status ? fill(x.titleStatus, { status }) : x.title,
        body: from ? fill(x.bodyFrom, { from }) : x.body,
        href: order,
      };
    }
    case "payment_reported": {
      const x = k.payment_reported;
      const a = amount(p, "amount_usd");
      const m = str(p, "method");
      const method = m ? ((t.notif.methods as Record<string, string>)[m] ?? m) : null;
      return {
        icon: "payment",
        title: number ? fill(x.titleNamed, { number }) : x.title,
        body: a != null && method ? fill(x.bodyAmountMethod, { amount: f.usd(a), method }) : a != null ? fill(x.bodyAmount, { amount: f.usd(a) }) : x.body,
        href: order,
      };
    }
    case "payment_confirmed": {
      const x = k.payment_confirmed;
      const a = amount(p, "amount_usd");
      return {
        icon: "payment",
        title: number ? fill(x.titleNamed, { number }) : x.title,
        body: a != null ? fill(x.bodyAmount, { amount: f.usd(a) }) : x.body,
        href: order,
      };
    }
    case "verification_result": {
      const x = k.verification_result;
      const name = str(p, "company_name") ?? "";
      const st = str(p, "status");
      const note = str(p, "note");
      const head = st === "verified" ? x.verified : st === "rejected" ? x.rejected : x.pending;
      return {
        icon: "generic",
        title: x.title,
        body: `${fill(head, { name })}${note ? ` ${fill(x.bodyNote, { note })}` : ""}`,
        href: `${base}/cuenta`,
      };
    }
    default:
      return { icon: "generic", title: t.notif.generic.title, body: t.notif.generic.body, href: null };
  }
}
