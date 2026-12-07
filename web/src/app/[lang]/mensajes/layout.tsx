import { asLang } from "@/i18n/config";
import { getDict } from "@/i18n";
import { Conversations } from "@/components/chat/conversations";

/**
 * Mesajlar: masaüstünde liste + sohbet iki sütun (sütunlar kendi içinde kayar).
 * Mobilde tek sütun: liste /mensajes sayfasında, sohbet /mensajes/[id] sayfasında.
 */
export default async function MessagesLayout({ children, params }: LayoutProps<"/[lang]/mensajes">) {
  const lang = asLang((await params).lang);
  const t = getDict(lang);
  return (
    <div className="mx-auto grid max-w-[1440px] lg:-mb-12 lg:h-[calc(100dvh-97px)] lg:grid-cols-[340px_minmax(0,1fr)] lg:border-x lg:border-line xl:grid-cols-[380px_minmax(0,1fr)]">
      <aside className="hidden min-h-0 overflow-y-auto border-r border-line bg-paper lg:block">
        <Conversations lang={lang} t={t} titleAs="h2" />
      </aside>
      <div className="min-h-0 min-w-0">{children}</div>
    </div>
  );
}
