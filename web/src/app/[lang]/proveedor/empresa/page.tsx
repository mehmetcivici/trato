import { Suspense } from "react";
import { BadgeCheck, Clock3, ShieldAlert } from "lucide-react";
import { data, getContext, type CompanyProfile } from "@/data";
import { requestVerificationAction } from "@/actions/supplier";
import { getDict, getLang, type Dict, type Lang } from "@/i18n";
import { errorText } from "@/i18n/errors";
import { fmt } from "@/i18n/format";
import { fill } from "@/i18n/l10n";
import { TR_PROVINCES } from "@/config/regions";
import { cx } from "@/lib/cx";
import { Button } from "@/components/ui/button";
import { Field, Textarea } from "@/components/ui/form";
import { ErrorState, Loading, Skeleton } from "@/components/ui/states";
import { Notice, OnlySuppliers, SellerTabs } from "@/components/supplier/bits";
import { CompanyForm } from "@/components/supplier/company-form";
import { isSupplierCtx } from "@/components/supplier/editor-view";

/** companies.employees_range değerleri (şema yorumu; reference_data.constants.employees_ranges ile aynı) */
const EMPLOYEE_RANGES = ["1-10", "11-50", "51-200", "201-500", "500+"];

export async function generateMetadata() {
  return { title: getDict(await getLang()).sellerCompany.title };
}

export default async function CompanyPage({ searchParams }: PageProps<"/[lang]/proveedor/empresa">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-[1200px] px-4 pt-1 lg:px-6 lg:pt-3">
      <Suspense
        fallback={
          <Loading label={t.common.loading} className="space-y-4 pt-4">
            <Skeleton className="h-8 w-64" />
            <Skeleton className="h-72 w-full" />
            <Skeleton className="h-40 w-full" />
          </Loading>
        }
      >
        <Company lang={lang} t={t} searchParams={searchParams} />
      </Suspense>
    </div>
  );
}

async function Company({ lang, t, searchParams }: { lang: Lang; t: Dict; searchParams: PageProps<"/[lang]/proveedor/empresa">["searchParams"] }) {
  const ctx = await getContext();
  if (!isSupplierCtx(ctx)) return <OnlySuppliers lang={lang} t={t.seller} />;
  const [profile, ports, sp] = await Promise.all([data().getMyCompany(), data().listPorts(), searchParams]);
  const one = (v: string | string[] | undefined) => (Array.isArray(v) ? v[0] : v) ?? "";
  const c = t.sellerCompany;
  if (!profile) return <ErrorState className="mt-6" title={errorText(t.errors, "company_not_found")} />;
  return (
    <>
      <SellerTabs lang={lang} t={t.seller} active="company" slug={profile.company.slug} />
      <h1 className="t-head mb-4 text-[22px] leading-7 lg:text-[24px]">{c.title}</h1>
      {one(sp.guardado) && <Notice className="mb-4">{c.saved}</Notice>}
      {one(sp.verificacion) && <Notice className="mb-4">{c.verification.requested}</Notice>}
      {one(sp.error) && <ErrorState className="mb-4" title={errorText(t.errors, one(sp.error))} />}
      <div className="grid grid-cols-[minmax(0,1fr)] gap-x-8 gap-y-5 lg:grid-cols-[minmax(0,1fr)_340px]">
        <div className="min-w-0 lg:order-1">
          <CompanyForm
            key={JSON.stringify([profile.company, profile.private])}
            lang={lang}
            t={{ sellerCompany: t.sellerCompany, sellerForm: t.sellerForm, errors: t.errors, common: t.common }}
            profile={profile}
            provinces={TR_PROVINCES}
            ports={ports.filter((p) => p.role === "origin").map((p) => ({ code: p.code, name: p.name }))}
            employeeRanges={EMPLOYEE_RANGES}
          />
        </div>
        <aside className="flex min-w-0 flex-col gap-4 lg:order-2 lg:sticky lg:top-[120px] lg:self-start">
          <Verification lang={lang} t={t} profile={profile} />
        </aside>
      </div>
    </>
  );
}

/** Doğrulama durumu + istek (request_verification — backend.md dalga 4). */
function Verification({ lang, t, profile }: { lang: Lang; t: Dict; profile: CompanyProfile }) {
  const v = t.sellerCompany.verification;
  const co = profile.company;
  const pv = profile.private;
  const f = fmt(lang);
  const ready = Boolean(pv?.legal_name?.trim() && pv?.tax_id?.trim());
  const canRequest = co.verification === "none" || co.verification === "rejected";
  const Icon = co.verification === "verified" ? BadgeCheck : co.verification === "pending" ? Clock3 : ShieldAlert;
  return (
    <section aria-labelledby="ver-h" className="rounded-box border border-line bg-paper p-4" data-testid="verification">
      <h2 id="ver-h" className="t-head flex items-center gap-2 text-[15px]">
        <Icon aria-hidden className={cx("size-5", co.verification === "verified" ? "text-ok-ink" : co.verification === "rejected" ? "text-signal-ink" : "text-ink-2")} />
        {v.title}
        <span className="t-narrow ml-auto text-sm font-semibold text-ink-2">{t.supplier.verification[co.verification]}</span>
      </h2>
      <p className="mt-2 text-sm text-ink-2">
        {co.verification === "verified"
          ? fill(v.verified, { date: co.verified_at ? f.date(co.verified_at) : "—" })
          : co.verification === "pending"
            ? co.verification_requested_at
              ? fill(v.pending, { date: f.date(co.verification_requested_at) })
              : v.pendingNoDate
            : co.verification === "rejected"
              ? v.rejected
              : v.none}
      </p>
      {pv?.verification_note && co.verification !== "verified" && (
        <p className="mt-2 border-l-2 border-ink-3 pl-2 text-sm">{fill(v.adminNote, { note: pv.verification_note })}</p>
      )}
      {canRequest && (
        <form action={requestVerificationAction} className="mt-3 flex flex-col gap-2 border-t border-line pt-3">
          <input type="hidden" name="lang" value={lang} />
          <Field id="ver-note" label={v.requestNote} optional={t.common.optional}>
            <Textarea id="ver-note" name="note" rows={2} maxLength={2000} />
          </Field>
          <Button type="submit" variant="secondary" disabled={!ready} aria-describedby={ready ? undefined : "ver-needs"}>
            {v.request}
          </Button>
          {!ready && (
            <p id="ver-needs" className="text-xs text-ink-2">
              {v.needs}
            </p>
          )}
        </form>
      )}
    </section>
  );
}
