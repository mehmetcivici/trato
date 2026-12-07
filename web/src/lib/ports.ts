import type { Port } from "@/data/types";

/** Liman kodundan liman (listede yoksa ad = kod). */
export function portOf(ports: Port[], code: string) {
  return ports.find((p) => p.code === code) ?? { code, name: code };
}
