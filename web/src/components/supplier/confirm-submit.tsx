"use client";

import { buttonClass } from "@/components/ui/button";

/** Geri alınamaz eylem düğmesi: JS varsa confirm() ister; yoksa form doğrudan gönderilir. */
export function ConfirmSubmit({ label, confirm }: { label: string; confirm: string }) {
  return (
    <button
      type="submit"
      className={buttonClass({ variant: "danger", size: "sm" })}
      data-confirm-delete
      onClick={(e) => {
        if (!window.confirm(confirm)) e.preventDefault();
      }}
    >
      {label}
    </button>
  );
}
