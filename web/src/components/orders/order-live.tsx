"use client";

import { useEffect, useRef } from "react";
import { useRouter } from "next/navigation";
import { withBrowserClient } from "@/lib/supabase/browser-lazy";
import { startLive, whenOnline } from "@/lib/live-channel";

/**
 * Sipariş sayfalarını Realtime ile tazeler: `orders` (durum, ödenen, gemi/BL),
 * `order_events` ve `payments` (ödeme bildirimi/onayı; durum değiştirmeyen kısmi ödeme dahil)
 * değişince sunucu bileşenleri yeniden çizilir (router.refresh). RLS: yalnız iki tarafın satırları
 * gelir. `orderId` verilmezse kullanıcının tüm siparişleri (liste sayfası).
 */
export function OrderLive({ orderId }: { orderId?: string }) {
  const router = useRouter();
  const timer = useRef<ReturnType<typeof setTimeout> | null>(null);
  // İstemci tembel yüklenir: supabase-js (≈68 KB gz) sayfanın hidrasyonunu bekletmesin (lib/supabase/browser-lazy.ts).
  useEffect(
    () =>
      withBrowserClient((sb) => {
        const refresh = () => {
          if (timer.current) clearTimeout(timer.current);
          timer.current = setTimeout(whenOnline(() => router.refresh()), 250);
        };
        // abonelik reddinde yeniden dener; yeniden katılınca / çevrimiçi olunca kaçanlar için tazeler (lib/live-channel.ts)
        const stop = startLive({
          name: orderId ? `order-${orderId}` : "orders-list",
          open: (topic, onStatus) =>
            sb
              .channel(topic)
              .on("postgres_changes", { event: "*", schema: "public", table: "orders", ...(orderId ? { filter: `id=eq.${orderId}` } : {}) }, refresh)
              .on(
                "postgres_changes",
                { event: "INSERT", schema: "public", table: "order_events", ...(orderId ? { filter: `order_id=eq.${orderId}` } : {}) },
                refresh,
              )
              .on("postgres_changes", { event: "*", schema: "public", table: "payments", ...(orderId ? { filter: `order_id=eq.${orderId}` } : {}) }, refresh)
              .subscribe((s) => onStatus(s)),
          close: (ch) => void sb.removeChannel(ch),
          onCatchUp: refresh,
        });
        return () => {
          if (timer.current) clearTimeout(timer.current);
          stop();
        };
      }),
    [orderId, router],
  );
  // Ek bağlantıları (dekont, proforma) 1 saatlik imzalı adres: açık kalan sipariş sayfası 45 dk'da bir
  // tazelenir ki bağlantılar ölmesin (data/supabase/orders.ts SIGNED_TTL). Sekme gizliyken atlanır.
  useEffect(() => {
    if (!orderId) return;
    const id = setInterval(() => {
      if (document.visibilityState === "visible") router.refresh();
    }, 45 * 60_000);
    return () => clearInterval(id);
  }, [orderId, router]);
  return null;
}
