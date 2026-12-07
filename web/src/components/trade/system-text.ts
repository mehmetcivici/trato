import type { Dict } from "@/i18n/dict/es";
import { fill } from "@/i18n/l10n";
import type { Message } from "@/data/types";

/** Sistem mesajı metni (system_event → sözlük). Sunucu ve istemcide kullanılabilir. */
export function systemText(m: Message, t: Dict["chat"], orderStatus: Dict["order"]["status"], orderNumber?: string | null) {
  const ev = m.system_event ?? "";
  if (ev === "quote_accepted") return fill(t.system.quote_accepted, { order: orderNumber ?? "" });
  if (ev === "quote_declined") return t.system.quote_declined;
  if (ev === "quote_withdrawn") return t.system.quote_withdrawn;
  if (ev.startsWith("order_status:")) {
    const st = ev.slice("order_status:".length) as keyof typeof orderStatus;
    return fill(t.system.order_status, { status: orderStatus[st] ?? st });
  }
  return t.kinds.system;
}
