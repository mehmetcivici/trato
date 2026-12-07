import { Suspense, type ReactNode } from "react";
import Link from "next/link";
import { Bell, ChevronRight, ShieldCheck, Store } from "lucide-react";
import { data } from "@/data";
import { signOutAction } from "@/actions/auth";
import type { Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { fmt } from "@/i18n/format";
import { plural } from "@/i18n/l10n";
import { getSaveData } from "@/lib/request";
import { Button } from "@/components/ui/button";
import { EmptyState, Loading, Skeleton } from "@/components/ui/states";
import { VerificationMark } from "@/components/trade/supplier-badge";
import { DataSaverToggle } from "@/components/shell/data-saver-toggle";
import { BuyerCompanyForm, ProfileForm, VerificationRequestForm } from "@/components/account/forms";

export async function generateMetadata() {
  return { title: getDict(await getLang()).account.title };
}

export default async function AccountPage() {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-3xl px-4 pt-4 lg:pt-6">
      <h1 className="t-head text-[22px] leading-7">{t.account.title}</h1>
      <Suspense
        fallback={
          <Loading label={t.common.loading} className="mt-4 space-y-3">
            <Skeleton className="h-24 w-full" />
            <Skeleton className="h-72 w-full" />
          </Loading>
        }
      >
        <Account lang={lang} t={t} />
      </Suspense>
    </div>
  );
}

function Section({ id, title, hint, children }: { id: string; title: string; hint?: string; children: ReactNode }) {
  return (
    <section aria-labelledby={id} className="rounded-box border border-line bg-paper p-4 sm:p-5">
      <h2 id={id} className="t-head text-[16px]">
        {title}
      </h2>
      {hint && <p className="mt-1 max-w-prose text-sm text-ink-2">{hint}</p>}
      <div className="mt-4">{children}</div>
    </section>
  );
}

function ShortcutLink({ href, icon, label, badge }: { href: string; icon: ReactNode; label: string; badge?: string }) {
  return (
    <Link href={href} className="flex min-h-12 items-center gap-3 px-4 py-2 text-[14px] font-medium hover:bg-ground">
      <span aria-hidden className="text-ink-2">
        {icon}
      </span>
      <span className="flex-1">{label}</span>
      {badge && <span className="t-data rounded-tag bg-signal-ink px-1.5 text-[12px] font-bold text-paper">{badge}</span>}
      <ChevronRight aria-hidden className="size-4 text-ink-3" />
    </Link>
  );
}

async function Account({ lang, t }: { lang: Lang; t: Dict }) {
  const db = data();
  const [detail, ctx, saveData, ports] = await Promise.all([db.getAccountDetail(), db.getContext(), getSaveData(), db.listPorts()]);
  if (!detail) return <EmptyState className="mt-4" title={t.account.title} />;
  const { profile, company: c } = detail;
  const base = `/${lang}`;
  const role = profile.role;
  const nameNode = c ? (
    <>
      {c.name}
      <VerificationMark status={c.verification} t={t.supplier} />
    </>
  ) : null;
  const unread = ctx.unread_notifications;
  const at = { account: t.account, errors: t.errors, lang: t.lang };

  return (
    <div className="mt-4 space-y-4">
      <section aria-label={t.account.company} className="rounded-box border border-line bg-paper">
        <div className="p-4 sm:p-5">
          <p className="t-narrow text-xs text-ink-3-text">{t.account.roles[role]}</p>
          <p className="mt-0.5 flex flex-wrap items-center gap-x-3 text-[18px] font-semibold">
            {c ? nameNode : profile.full_name}
          </p>
          {c && (
            <p className="t-data mt-1 text-sm text-ink-2">
              {[c.city, c.region].filter(Boolean).join(", ")}
              {detail.email && <span className="text-ink-3-text"> · {detail.email}</span>}
            </p>
          )}
        </div>
        <div className="divide-y divide-line border-t border-line">
          <ShortcutLink
            href={`${base}/notificaciones`}
            icon={<Bell className="size-[18px]" strokeWidth={1.75} />}
            label={t.account.notificationsLink}
            badge={unread > 0 ? plural(lang, unread, t.nav.unread) : undefined}
          />
          {role === "supplier" && (
            <ShortcutLink href={`${base}/proveedor/empresa`} icon={<Store className="size-[18px]" strokeWidth={1.75} />} label={t.account.supplierProfileLink} />
          )}
          {role === "admin" && (
            <ShortcutLink href={`${base}/admin`} icon={<ShieldCheck className="size-[18px]" strokeWidth={1.75} />} label={t.account.adminLink} />
          )}
        </div>
      </section>

      <Section id="acc-profile" title={t.account.profile} hint={t.account.profileHint}>
        <ProfileForm lang={lang} profile={profile} email={detail.email} t={at} />
      </Section>

      {role === "buyer" && c && (
        <Section id="acc-company" title={t.account.companyData} hint={t.account.companyDataHint}>
          <BuyerCompanyForm lang={lang} company={c} priv={detail.private} ports={ports.filter((p) => p.role === "destination")} t={at} nameNode={nameNode} />
        </Section>
      )}

      {role === "supplier" && c && (
        <Section id="acc-company" title={t.account.supplierProfile} hint={t.account.supplierProfileHint}>
          <Link href={`${base}/proveedor/empresa`} className="inline-flex h-11 items-center rounded-box border border-sea px-4 lg:h-10 text-[14px] font-semibold text-sea hover:bg-sea-wash">
            {t.account.supplierProfileLink}
          </Link>
        </Section>
      )}

      {c && role !== "admin" && (
        <Section id="acc-verify" title={t.account.verification} hint={t.account.verifyHint}>
          {c.verification === "verified" ? (
            <p className="text-sm font-semibold text-ok-ink">{t.supplier.verification.verified}</p>
          ) : c.verification === "pending" ? (
            <p className="text-sm text-ink-2">
              {t.account.verifyPending}
              {c.verification_requested_at && ` (${fmt(lang).date(c.verification_requested_at)})`}
            </p>
          ) : (
            <VerificationRequestForm lang={lang} t={at} />
          )}
        </Section>
      )}

      <Section id="acc-prefs" title={t.account.dataSaver} hint={t.account.dataSaverHint}>
        <DataSaverToggle initial={saveData} label={t.account.dataSaver} on={t.account.dataSaverOn} off={t.account.dataSaverOff} persist />
      </Section>

      <form action={signOutAction}>
        <input type="hidden" name="lang" value={lang} />
        <Button type="submit" variant="quiet">
          {t.account.signOut}
        </Button>
      </form>
    </div>
  );
}
