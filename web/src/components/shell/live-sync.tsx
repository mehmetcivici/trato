"use client";

import { useEffect, useRef } from "react";
import { useRouter } from "next/navigation";
import { withBrowserClient } from "@/lib/supabase/browser-lazy";
import { startLive, whenOnline } from "@/lib/live-channel";

/**
 * Oturum açıkken konuşma değişikliklerini (yeni mesaj → son mesaj, okunmamış sayacı, sıra) Realtime ile
 * dinler ve sunucu bileşenlerini yeniler (rozet, liste). RLS: yalnız kendi konuşmaları gelir.
 * Sohbet ekranı mesajları ayrıca kendi kanalıyla anında ekler (ThreadView).
 */
export function LiveSync() {
  const router = useRouter();
  const timer = useRef<ReturnType<typeof setTimeout> | null>(null);
  // supabase-js kabuk paketine girmesin diye istemci tembel yüklenir (lib/supabase/browser-lazy.ts).
  useEffect(
    () =>
      withBrowserClient((sb) => {
        const refresh = () => {
          if (timer.current) clearTimeout(timer.current);
          timer.current = setTimeout(whenOnline(() => router.refresh()), 300);
        };
        // abonelik reddinde yeniden dener; yeniden katılınca / çevrimiçi olunca kaçanlar için tazeler (lib/live-channel.ts)
        const stop = startLive({
          name: "trato-conversations",
          open: (topic, onStatus) =>
            sb
              .channel(topic)
              .on("postgres_changes", { event: "*", schema: "public", table: "conversations" }, refresh)
              .subscribe((s) => onStatus(s)),
          close: (ch) => void sb.removeChannel(ch),
          onCatchUp: refresh,
        });
        return () => {
          if (timer.current) clearTimeout(timer.current);
          stop();
        };
      }),
    [router],
  );
  return null;
}
