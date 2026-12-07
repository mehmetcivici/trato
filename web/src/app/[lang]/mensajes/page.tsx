import { MessageSquare } from "lucide-react";
import { asLang } from "@/i18n/config";
import { getDict } from "@/i18n";
import { Conversations } from "@/components/chat/conversations";

export default async function MessagesIndex({ params }: PageProps<"/[lang]/mensajes">) {
  const lang = asLang((await params).lang);
  const t = getDict(lang);
  return (
    <>
      <div className="bg-paper lg:hidden">
        <Conversations lang={lang} t={t} withActive={false} />
      </div>
      <div className="hidden h-full items-center justify-center bg-ground p-8 lg:flex">
        <div className="max-w-sm text-center">
          {/* Masaüstünde liste yan sütunda (h2); sayfanın h1'i burada, görünmez. */}
          <h1 className="sr-only">{t.chat.title}</h1>
          <MessageSquare aria-hidden className="mx-auto size-6 text-ink-3-text" />
          <p className="t-head mt-3 text-base">{t.chat.select}</p>
          <p className="mt-1 text-sm text-ink-2">{t.chat.selectHint}</p>
        </div>
      </div>
    </>
  );
}
