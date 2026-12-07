import type { ReactNode } from "react";
import Link from "next/link";
import { CircleCheck, ExternalLink } from "lucide-react";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import type { ProductStatus } from "@/data/types";
import { buttonClass } from "@/components/ui/button";
import { EmptyState } from "@/components/ui/states";
import { cx } from "@/lib/cx";

/** Başarı bildirimi: ince `ok` çerçeve, tek satır. */
export function Notice({ children, className }: { children: ReactNode; className?: string }) {
  return (
    <p role="status" className={cx("flex items-start gap-2 rounded-box border border-ok/50 bg-paper px-3 py-2 text-sm text-ok-ink", className)}>
      <CircleCheck aria-hidden className="mt-px size-4 shrink-0" />
      <span className="min-w-0">{children}</span>
    </p>
  );
}

/** Ürün durumu etiketi (2 px köşe). Yayında = sea, taslak = kesik çizgi, duraklatıldı = gri. */
export function StatusChip({ status, t, className }: { status: ProductStatus; t: Dict["seller"]["status"]; className?: string }) {
  return (
    <span
      className={cx(
        "t-narrow inline-flex h-5 items-center rounded-tag border px-1.5 text-xs font-semibold whitespace-nowrap",
        status === "active" && "border-sea bg-sea-wash text-sea-deep",
        status === "draft" && "border-dashed border-ink-3 bg-paper text-ink-2",
        status === "paused" && "border-line bg-ground text-ink-2",
        className,
      )}
    >
      {t[status]}
    </span>
  );
}

/** Tedarikçi paneli sekmeleri: Ürünlerim · Şirket profili · Vitrinim (yeni sekme değil, halka açık sayfa). */
export function SellerTabs({
  lang,
  t,
  active,
  slug,
}: {
  lang: Lang;
  t: Dict["seller"];
  active: "products" | "company";
  slug: string | null;
}) {
  const item = (key: "products" | "company", href: string) => (
    <li key={key} className="flex">
      <Link
        href={href}
        aria-current={active === key ? "page" : undefined}
        className={cx(
          "relative flex h-11 items-center px-3 text-sm font-medium whitespace-nowrap lg:h-10",
          active === key ? "text-ink after:absolute after:inset-x-3 after:bottom-0 after:h-0.5 after:bg-sea" : "text-ink-2 hover:text-ink",
        )}
      >
        {t.tabs[key]}
      </Link>
    </li>
  );
  return (
    <nav aria-label={t.panel} className="-mx-4 mb-4 overflow-x-auto border-b border-line px-1 [scrollbar-width:none] lg:mx-0 lg:px-0">
      <ul className="flex items-stretch">
        {item("products", `/${lang}/proveedor/productos`)}
        {item("company", `/${lang}/proveedor/empresa`)}
        {slug && (
          <li className="ml-auto flex">
            <Link href={`/${lang}/proveedores/${slug}`} className="flex h-11 items-center gap-1 px-3 text-sm font-medium whitespace-nowrap text-sea hover:underline lg:h-10">
              {t.tabs.storefront}
              <ExternalLink aria-hidden className="size-3.5" />
            </Link>
          </li>
        )}
      </ul>
    </nav>
  );
}

/** Alıcı/admin bu sayfalara girerse: ne olduğunu ve nereye gideceğini söyler. */
export function OnlySuppliers({ lang, t }: { lang: Lang; t: Dict["seller"] }) {
  return (
    <EmptyState
      className="mt-6"
      title={t.onlySuppliers}
      text={t.onlySuppliersText}
      action={
        <Link href={`/${lang}`} className={buttonClass({ variant: "secondary", size: "sm" })}>
          {t.backToMarket}
        </Link>
      }
    />
  );
}

/** "Falta ES, EN" — eksik dil kodları (büyük harf kod; dil adı değil). */
export function missingLangs(obj: Partial<Record<"es" | "tr" | "en", string>> | null | undefined): string[] {
  return (["es", "tr", "en"] as const).filter((l) => !obj?.[l]?.trim()).map((l) => l.toUpperCase());
}
