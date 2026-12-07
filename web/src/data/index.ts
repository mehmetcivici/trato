import "server-only";
import { cache } from "react";
import type { DataSource } from "./source";
import { fixtureSource } from "./fixtures/source";
import { supabaseSource } from "./supabase/source";

/**
 * Etkin veri kaynağı: Supabase (varsayılan). `TRATO_DATA=fixtures` ile sabit veri
 * (testler, /design ve arka uç olmadan arayüz çalışması için).
 */
export function data(): DataSource {
  return process.env.TRATO_DATA === "fixtures" ? fixtureSource : supabaseSource;
}

/** `my_context()` — istek başına bir kez (React cache). Sunucu bileşenleri bunu kullanır. */
export const getContext = cache(() => data().getContext());

export type { DataSource } from "./source";
export * from "./types";
