import Link from "@/lib/lean-link";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { fill, l10n, plural } from "@/i18n/l10n";
import { qtyShort, unitShort } from "@/i18n/labels";
import type { ProductListRow } from "@/data/types";
import { cx } from "@/lib/cx";
import { PriceTag } from "./price-tag";
import { ProductImage } from "./product-image";
import { SupplierLine } from "./supplier-badge";

export type ProductCardText = Pick<Dict, "price" | "units" | "supplier" | "common" | "states">;

/**
 * Ürün kartı (list_products satırı). Tüm kart tıklanır; bağlantı başlıktadır (erişilebilir ad),
 * ::after ile kartı kaplar.
 */
export function ProductCard({
  row,
  href,
  portName,
  lang,
  t,
  saveData,
  eager,
  className,
}: {
  row: ProductListRow;
  href: string;
  portName: string;
  lang: Lang;
  t: ProductCardText;
  saveData?: boolean;
  eager?: boolean;
  className?: string;
}) {
  const title = l10n(row.title, lang);
  return (
    <article
      className={cx(
        "group relative flex min-w-0 flex-col overflow-hidden rounded-box border border-line bg-paper",
        "hover:border-ink-3 has-[h3_a:focus-visible]:outline-2 has-[h3_a:focus-visible]:outline-offset-2 has-[h3_a:focus-visible]:outline-sea",
        className,
      )}
    >
      <ProductImage
        path={row.image_path}
        alt=""
        title={title}
        saveData={saveData}
        eager={eager}
        noImageLabel={t.states.noImage}
        className="aspect-[4/3] w-full border-b border-line"
      />
      <div className="@container flex flex-1 flex-col gap-2 p-3">
        <h3 className="line-clamp-2 min-h-9 text-sm leading-[18px] font-medium">
          <Link href={href} className="after:absolute after:inset-0 focus-visible:outline-none">
            {title}
          </Link>
        </h3>
        <PriceTag
          fob={row.price_moq_usd}
          unitShort={unitShort(t.units, row.unit)}
          landed={row.landed_unit_usd}
          portName={portName}
          portCode={row.dest_port}
          fobPortCode={row.fob_port}
          t={t.price}
          lang={lang}
          size="sm"
        />
        <p className="t-data flex flex-wrap gap-x-2 text-xs text-ink-2">
          <span>{fill(t.price.moq, { qty: qtyShort(lang, t.units, row.unit, row.moq) })}</span>
          <span aria-hidden className="text-line">|</span>
          <span>{plural(lang, row.lead_time_days, t.common.days)}</span>
        </p>
        <SupplierLine
          name={row.company_name}
          verification={row.company_verification}
          avgResponseMinutes={row.company_avg_response_minutes ?? null}
          t={t.supplier}
          className="mt-auto border-t border-line pt-2"
          href={row.company_slug ? `/${lang}/proveedores/${row.company_slug}` : undefined}
        />
      </div>
    </article>
  );
}
