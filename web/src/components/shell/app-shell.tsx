import { Suspense, type ReactNode } from "react";
import Link from "next/link";
import { Search } from "lucide-react";
import { data, getContext } from "@/data";
import { buttonClass } from "@/components/ui/button";
import { LiveSync } from "./live-sync";
import { BellStatic } from "@/components/notifications/bell";
import { NotificationBellLive } from "@/components/notifications/notification-bell";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { fmt } from "@/i18n/format";
import { fill, plural } from "@/i18n/l10n";
import { getDestPort } from "@/lib/request";
import { LangLinks, LangSwitch } from "./lang-switch";
import { Logo } from "./logo";
import { BottomNav, BottomNavLinks, TopNav, TopNavLinks, type NavItem } from "./nav";
import { PortSelect } from "./port-select";
import { SiteFooter } from "./site-footer";

/**
 * Uygulama kabuğu. Masaüstü (lg+): üst çubuk (arama + varış limanı + dil + hesap) ve bölüm sekmeleri.
 * Mobil: ince üst çubuk (logo + liman + dil) ve alt gezinme.
 * İstek anında okunan her parça (çerez, oturum, okunmamış sayısı, kur) kendi Suspense sınırındadır.
 */
type Role = "buyer" | "supplier" | "admin" | null;

/** Role göre gezinme: ziyaretçi (halka açık bölümler), alıcı, tedarikçi ("Mis productos" yer tutucu). */
function navItems(lang: Lang, t: Dict, role: Role, unread: number, notifs = 0): { top: NavItem[]; bottom: NavItem[] } {
  const base = `/${lang}`;
  const msg: NavItem = { key: "messages", href: `${base}/mensajes`, label: t.nav.messages, badge: unread, badgeLabel: plural(lang, unread, t.nav.unread) };
  const orders: NavItem = { key: "orders", href: `${base}/pedidos`, label: t.nav.orders };
  const market: NavItem = { key: "home", href: base, label: t.nav.market };
  const rfqs: NavItem = { key: "rfqs", href: `${base}/solicitudes`, label: t.nav.rfqs };
  const suppliers: NavItem = { key: "suppliers", href: `${base}/proveedores`, label: t.seller.directoryNav };
  // Tedarikçi ürün yönetimi sayfası sonraki dalgada yazılacak (CONVENTIONS.md → bağlantı noktaları).
  const myProducts: NavItem = { key: "myProducts", href: `${base}/proveedor/productos`, label: t.seller.myProducts };
  const home: NavItem = { ...market, label: t.nav.home };
  const account: NavItem = {
    key: "account",
    href: role ? `${base}/cuenta` : `${base}/ingresar`,
    label: role ? t.nav.account : t.nav.signIn,
    badge: role ? notifs : 0,
    badgeLabel: role ? plural(lang, notifs, t.nav.unread) : undefined,
  };
  const adminItem: NavItem = { key: "admin", href: `${base}/admin`, label: t.admin.title };
  if (!role) return { top: [market, rfqs, suppliers], bottom: [home, rfqs, suppliers, account] };
  if (role === "admin") return { top: [market, rfqs, suppliers, adminItem], bottom: [home, rfqs, adminItem, account] };
  if (role === "supplier") return { top: [market, rfqs, msg, orders, myProducts], bottom: [home, rfqs, msg, orders, { ...myProducts, label: t.seller.myProductsShort }, account] };
  return { top: [market, rfqs, msg, orders, suppliers], bottom: [home, rfqs, msg, orders, account] };
}

/**
 * Uygulama kabuğu. Masaüstü (lg+): üst çubuk (arama + varış limanı + dil + hesap) ve bölüm sekmeleri.
 * Mobil: ince üst çubuk (logo + liman + dil) ve alt gezinme.
 * İstek anında okunan her parça (çerez, oturum, okunmamış sayısı, kur) kendi Suspense sınırındadır.
 */
export function AppShell({ lang, t, children }: { lang: Lang; t: Dict; children: ReactNode }) {
  const base = `/${lang}`;
  const guest = navItems(lang, t, null, 0);
  const langProps = { current: lang, label: t.lang.label, names: t.lang.names };

  return (
    <>
      <a
        href="#main"
        className="sr-only z-50 rounded-box bg-ink px-3 py-2 text-paper focus:not-sr-only focus:fixed focus:top-2 focus:left-2"
      >
        {t.nav.skip}
      </a>
      <header className="sticky top-0 z-30 border-b border-line bg-paper">
        <div className="mx-auto flex h-14 max-w-[1440px] items-center gap-3 px-4 lg:gap-5 lg:px-6">
          <Logo href={base} />
          <form action={base} role="search" className="relative hidden max-w-[560px] flex-1 lg:block">
            <label htmlFor="q-top" className="sr-only">
              {t.search.label}
            </label>
            <Search aria-hidden className="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-ink-3-text" />
            <input
              id="q-top"
              name="q"
              type="search"
              placeholder={t.search.placeholder}
              className="h-10 w-full rounded-box border border-line bg-ground pr-24 pl-9 text-[14px] placeholder:text-ink-3-text hover:border-ink-3 focus:bg-paper field-focus"
            />
            <button
              type="submit"
              className="absolute top-1 right-1 h-8 rounded-tag bg-sea px-3 text-sm font-semibold text-paper hover:bg-sea-deep"
            >
              {t.search.submit}
            </button>
          </form>
          <div className="ml-auto flex items-center gap-2 lg:gap-3">
            <Suspense fallback={<PortSelectFallback t={t} />}>
              <PortSelectLive t={t} />
            </Suspense>
            <Suspense fallback={<LangLinks {...langProps} />}>
              <LangSwitch {...langProps} />
            </Suspense>
            <Suspense fallback={<BellStatic label={t.notif.bell} />}>
              <NotificationBellLive lang={lang} t={t} />
            </Suspense>
            <Suspense fallback={<span className="hidden h-9 w-32 lg:block" />}>
              <AccountChip lang={lang} t={t} />
            </Suspense>
          </div>
        </div>
        <div className="hidden border-t border-line lg:block">
          <div className="mx-auto flex max-w-[1440px] items-center justify-between px-3">
            <Suspense fallback={<TopNavLinks items={guest.top} label={t.nav.primary} />}>
              <Nav lang={lang} t={t}>{(n) => <TopNav items={n.top} label={t.nav.primary} />}</Nav>
            </Suspense>
            <Suspense fallback={null}>
              <FxLine lang={lang} t={t} />
            </Suspense>
          </div>
        </div>
      </header>
      <main id="main" className="flex-1 pb-6 lg:pb-12">
        {children}
      </main>
      <SiteFooter lang={lang} t={t} />
      <Suspense fallback={<BottomNavLinks items={guest.bottom} label={t.nav.primary} />}>
        <Nav lang={lang} t={t}>
          {(n, signedIn) => (
            <>
              <BottomNav items={n.bottom} label={t.nav.primary} />
              {signedIn && <LiveSync />}
            </>
          )}
        </Nav>
      </Suspense>
    </>
  );
}

async function Nav({
  lang,
  t,
  children,
}: {
  lang: Lang;
  t: Dict;
  children: (n: ReturnType<typeof navItems>, signedIn: boolean) => ReactNode;
}) {
  const ctx = await getContext().catch(() => null);
  const role = (ctx?.profile?.role ?? null) as Role;
  return children(navItems(lang, t, role, ctx?.unread_messages ?? 0, ctx?.unread_notifications ?? 0), Boolean(ctx?.profile));
}

async function PortSelectLive({ t }: { t: Dict }) {
  // kabuk her sayfada: liman okuması düşerse tüm site hata ekranına düşmesin → yer tutucu
  const [ports, port] = await Promise.all([data().listPorts().catch(() => null), getDestPort()]);
  if (!ports) return <PortSelectFallback t={t} />;
  const dest = ports.filter((p) => p.role === "destination");
  return (
    <>
      <span className="lg:hidden">
        <PortSelect ports={dest} value={port} label={t.port.label} short={t.port.short} compact />
      </span>
      <span className="hidden lg:block">
        <PortSelect ports={dest} value={port} label={t.port.label} short={t.port.short} />
      </span>
    </>
  );
}

function PortSelectFallback({ t }: { t: Dict }) {
  return (
    <span className="flex items-center">
      <span className="t-narrow mr-2 hidden text-xs text-ink-3-text lg:inline">{t.port.short}</span>
      <span className="h-11 w-20 rounded-box border border-line bg-ground lg:h-9 lg:w-44" />
    </span>
  );
}

async function AccountChip({ lang, t }: { lang: Lang; t: Dict }) {
  const ctx = await getContext().catch(() => null);
  if (!ctx?.profile || !ctx.company) {
    return (
      <span className="hidden items-center gap-2 lg:flex">
        <Link href={`/${lang}/ingresar`} className={buttonClass({ variant: "secondary", size: "sm" })}>
          {t.nav.signIn}
        </Link>
        <Link href={`/${lang}/registro`} className={buttonClass({ size: "sm" })}>
          {t.nav.register}
        </Link>
      </span>
    );
  }
  return (
    <Link
      href={`/${lang}/cuenta`}
      className="hidden h-9 max-w-56 flex-col justify-center rounded-box px-2 leading-tight hover:bg-ground lg:flex"
    >
      <span className="truncate text-[13px] font-semibold">{ctx.company.name}</span>
      <span className="t-narrow truncate text-[11px] text-ink-3-text">
        {t.account.roles[ctx.profile.role]} · {ctx.company.city ?? ctx.company.region ?? ""}
      </span>
    </Link>
  );
}

async function FxLine({ lang, t }: { lang: Lang; t: Dict }) {
  // fx_rates boşsa (taze kurulum) ya da Supabase anlık erişilemezse satır gizlenir; site çökmez
  const fx = await data()
    .getFxRate()
    .catch(() => null);
  if (!fx) return null;
  const f = fmt(lang);
  return (
    <p className="t-data pr-3 text-xs text-ink-2">
      {fill(t.fx.line, { rate: f.dec2(fx.rate) })} <span className="text-ink-3-text">{fill(t.fx.asOf, { date: f.date(fx.fetched_at) })}</span>
    </p>
  );
}
