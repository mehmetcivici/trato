"use client";

import { useSyncExternalStore, type ComponentProps } from "react";
import Link from "next/link";
import { DATA_SAVER_COOKIE } from "./prefs";

type NetworkInformation = EventTarget & { saveData?: boolean; effectiveType?: string };
const connection = (): NetworkInformation | undefined =>
  typeof navigator === "undefined" ? undefined : (navigator as Navigator & { connection?: NetworkInformation }).connection;

/**
 * Tasarruf kipi: hesap/çerez veri tasarrufu (`trato_ds=1`), tarayıcının Save-Data'sı ya da 2G sınıfı bağlantı.
 * Bu durumda bağlantılar görünür olunca önyükleme yapmaz (tıklayınca yüklenir).
 */
function leanNow(): boolean {
  if (typeof document === "undefined") return false;
  if (document.cookie.split("; ").includes(`${DATA_SAVER_COOKIE}=1`)) return true;
  const c = connection();
  return Boolean(c?.saveData) || c?.effectiveType === "2g" || c?.effectiveType === "slow-2g";
}

function subscribe(onChange: () => void) {
  const c = connection();
  c?.addEventListener?.("change", onChange);
  return () => c?.removeEventListener?.("change", onChange);
}

/** Sunucu ve hidrasyon anı: varsayılan önyükleme (işaretleme aynı; prefetch DOM'a yansımaz). */
const serverSnapshot = () => false;

export function useLeanNetwork(): boolean {
  return useSyncExternalStore(subscribe, leanNow, serverSnapshot);
}

/**
 * `next/link` yerine geçer (aynı özellikler). `prefetch` verilmemişse ve tasarruf kipi açıksa önyüklemeyi
 * kapatır. Liste/gezinme gibi ekranda çok bağlantı olan yerler için.
 */
export default function LeanLink(props: ComponentProps<typeof Link>) {
  const lean = useLeanNetwork();
  return <Link {...props} prefetch={props.prefetch ?? (lean ? false : undefined)} />;
}
