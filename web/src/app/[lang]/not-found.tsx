import Link from "next/link";
import { getDict, getLang } from "@/i18n";
import { buttonClass } from "@/components/ui/button";
import { EmptyState } from "@/components/ui/states";

export default async function NotFound() {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-[1440px] px-4 pt-6 lg:px-6">
      <EmptyState
        className="max-w-2xl"
        titleAs="h1"
        title={t.states.notFound}
        text={t.states.notFoundText}
        action={
          <Link href={`/${lang}`} className={buttonClass({ variant: "secondary", size: "sm" })}>
            {t.product.backToMarket}
          </Link>
        }
      />
    </div>
  );
}
