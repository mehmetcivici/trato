"use client";

import type { SelectHTMLAttributes } from "react";
import { Select } from "./form";

/** GET formundaki seçim değişince formu gönderir; JS yoksa yanındaki düğmeyle çalışır. */
export function AutoSubmitSelect(props: SelectHTMLAttributes<HTMLSelectElement>) {
  return <Select {...props} onChange={(e) => e.currentTarget.form?.requestSubmit()} />;
}
