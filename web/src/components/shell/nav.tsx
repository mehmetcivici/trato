"use client";

import Link from "@/lib/lean-link";
import { usePathname } from "next/navigation";
import { ClipboardList, House, MessageSquare, Package, ShieldCheck, Store, UserRound, Factory } from "lucide-react";
import { cx } from "@/lib/cx";

export type NavItem = {
  key: "home" | "rfqs" | "messages" | "orders" | "account" | "myProducts" | "admin" | "suppliers";
  href: string;
  label: string;
  badge?: number;
  badgeLabel?: string;
};

const icons = {
  home: House,
  rfqs: ClipboardList,
  messages: MessageSquare,
  orders: Package,
  account: UserRound,
  myProducts: Store,
  admin: ShieldCheck,
  suppliers: Factory,
};

function isActive(pathname: string, href: string) {
  const root = /^\/(es|tr|en)$/.test(href);
  if (root) return pathname === href || pathname.startsWith(`${href}/producto`);
  return pathname === href || pathname.startsWith(`${href}/`);
}

function Badge({ n, label, className }: { n?: number; label?: string; className?: string }) {
  if (!n) return null;
  return (
    <span className={cx("t-data inline-flex h-4 min-w-4 items-center justify-center rounded-tag bg-signal-ink px-1 text-[11px] font-bold text-paper", className)}>
      <span aria-hidden>{n > 99 ? "99+" : n}</span>
      {label && <span className="sr-only">{label}</span>}
    </span>
  );
}

/** Masaüstü bölüm sekmeleri (üst çubuğun ikinci satırı). */
export function TopNav({ items, label }: { items: NavItem[]; label: string }) {
  const pathname = usePathname() ?? "";
  return <TopNavLinks items={items} label={label} pathname={pathname} />;
}

export function TopNavLinks({ items, label, pathname = "" }: { items: NavItem[]; label: string; pathname?: string }) {
  return (
    <nav aria-label={label}>
      <ul className="flex items-stretch gap-1">
        {items.map((it) => {
          const active = isActive(pathname, it.href);
          return (
            <li key={it.key} className="flex">
              <Link
                href={it.href}
                aria-current={active ? "page" : undefined}
                className={cx(
                  "relative flex h-10 items-center gap-1.5 px-3 text-sm font-medium",
                  active ? "text-ink after:absolute after:inset-x-3 after:bottom-0 after:h-0.5 after:bg-sea" : "text-ink-2 hover:text-ink",
                )}
              >
                {it.label}
                <Badge n={it.badge} label={it.badgeLabel} />
              </Link>
            </li>
          );
        })}
      </ul>
    </nav>
  );
}

/** Mobil alt gezinme: Inicio, Solicitudes, Mensajes, Pedidos, Cuenta. */
export function BottomNav({ items, label }: { items: NavItem[]; label: string }) {
  const pathname = usePathname() ?? "";
  return <BottomNavLinks items={items} label={label} pathname={pathname} />;
}

export function BottomNavLinks({ items, label, pathname = "" }: { items: NavItem[]; label: string; pathname?: string }) {
  return (
    <nav
      aria-label={label}
      className="fixed inset-x-0 bottom-0 z-30 border-t border-line bg-paper pb-[env(safe-area-inset-bottom)] lg:hidden"
    >
      <ul className="mx-auto flex max-w-xl [&>li]:flex-1">
        {items.map((it) => {
          const Icon = icons[it.key];
          const active = isActive(pathname, it.href);
          return (
            <li key={it.key}>
              <Link
                href={it.href}
                aria-current={active ? "page" : undefined}
                className={cx(
                  "relative flex h-14 flex-col items-center justify-center gap-0.5 text-[11px] leading-3 font-medium",
                  active ? "text-sea" : "text-ink-2",
                )}
              >
                <span className="relative">
                  <Icon aria-hidden className="size-5" strokeWidth={active ? 2.25 : 1.75} />
                  <Badge n={it.badge} label={it.badgeLabel} className="absolute -top-1.5 left-3.5" />
                </span>
                <span className="t-narrow">{it.label}</span>
                {active && <span aria-hidden className="absolute inset-x-4 top-0 h-0.5 bg-sea" />}
              </Link>
            </li>
          );
        })}
      </ul>
    </nav>
  );
}
