"use client";

import "./globals.css";
import { usePathname } from "next/navigation";
import { archivo } from "./fonts";
import { asLang } from "@/i18n/config";
import { states } from "@/i18n/dict/states";
import { Button } from "@/components/ui/button";
import { ErrorState } from "@/components/ui/states";

/**
 * Kök düzen (`[lang]/layout.tsx`, AppShell) hata verirse devreye girer; `[lang]/error.tsx` kendi düzeninin
 * hatasını yakalamaz. Kendi <html>/<body>'si var; dil adresin ilk segmentinden (yalnız states sözlüğü pakete girer).
 */
export default function GlobalError({ retry }: { error: unknown; retry: () => void }) {
  const lang = asLang(usePathname()?.split("/")[1]);
  const t = states[lang];
  return (
    <html lang={lang} className={archivo.variable}>
      <body className="flex min-h-dvh flex-col">
        <title>{t.errorTitle}</title>
        <main className="mx-auto w-full max-w-[1440px] px-4 pt-10 lg:px-6">
          <ErrorState
            className="max-w-2xl"
            titleAs="h1"
            title={t.errorTitle}
            text={t.errorText}
            action={
              <Button variant="secondary" size="sm" onClick={() => retry()}>
                {t.retry}
              </Button>
            }
          />
        </main>
      </body>
    </html>
  );
}
