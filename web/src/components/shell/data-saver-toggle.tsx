"use client";

import { useState, useTransition } from "react";
import { useRouter } from "next/navigation";
import { setDataSaverAction } from "@/actions/account";
import { DATA_SAVER_COOKIE, setPrefCookie } from "@/lib/prefs";
import { cx } from "@/lib/cx";
import { safeAction } from "@/lib/safe-action";

/** Veri tasarrufu anahtarı: çerez her zaman; `persist` (oturum açık) ise profiles.data_saver da yazılır. */
export function DataSaverToggle({
  initial,
  label,
  on,
  off,
  persist = false,
}: {
  initial: boolean;
  label: string;
  on: string;
  off: string;
  persist?: boolean;
}) {
  const router = useRouter();
  const [value, setValue] = useState(initial);
  const [pending, start] = useTransition();
  return (
    <button
      type="button"
      role="switch"
      aria-checked={value}
      aria-label={label}
      disabled={pending}
      onClick={() => {
        const next = !value;
        setValue(next);
        setPrefCookie(DATA_SAVER_COOKIE, next ? "1" : "0");
        start(async () => {
          if (persist) await safeAction(() => setDataSaverAction(next));
          router.refresh();
        });
      }}
      className="inline-flex min-h-11 items-center gap-2 text-sm font-semibold lg:min-h-0"
    >
      <span className={cx("relative h-6 w-10 rounded-box border transition-colors", value ? "border-sea bg-sea" : "border-line bg-ground")}>
        <span className={cx("absolute top-0.5 size-[18px] rounded-tag border border-line bg-paper transition-all", value ? "left-[18px]" : "left-0.5")} />
      </span>
      {value ? on : off}
    </button>
  );
}
