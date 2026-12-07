"use client";

import { useState, useTransition } from "react";
import { useRouter } from "next/navigation";
import { BadgeCheck, Clock3, XCircle } from "lucide-react";
import { setVerificationAction } from "@/actions/admin";
import type { AdminCompanyRow } from "@/data/account-types";
import type { VerificationStatus } from "@/data/types";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { errorText } from "@/i18n/errors";
import { fmt } from "@/i18n/format";
import { fill } from "@/i18n/l10n";
import { Button } from "@/components/ui/button";
import { inputClass } from "@/components/ui/form";
import { cx } from "@/lib/cx";
import { safeAction } from "@/lib/safe-action";

export type AdminText = Pick<Dict, "admin" | "errors">;

function StatusChip({ status, label }: { status: VerificationStatus; label: string }) {
  const Icon = status === "verified" ? BadgeCheck : status === "rejected" ? XCircle : Clock3;
  return (
    <span
      className={cx(
        "t-narrow inline-flex items-center gap-1 rounded-tag border px-1.5 py-0.5 text-xs font-semibold",
        status === "verified" && "border-ok/40 text-ok-ink",
        status === "rejected" && "border-signal/50 text-signal-ink",
        (status === "pending" || status === "none") && "border-line text-ink-2",
      )}
    >
      <Icon aria-hidden className="size-3.5" />
      {label}
    </span>
  );
}

function Fact({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div className="min-w-0">
      <dt className="t-narrow text-xs text-ink-3-text">{label}</dt>
      <dd className="t-data mt-0.5 break-words text-sm">{children}</dd>
    </div>
  );
}

/** Doğrulama kuyruğu: şirket vitrini + özel bilgiler, not, onayla / reddet / beklemeye al. */
export function VerificationQueue({ lang, rows, t }: { lang: Lang; rows: AdminCompanyRow[]; t: AdminText }) {
  const router = useRouter();
  const f = fmt(lang);
  const a = t.admin;
  const [seen, setSeen] = useState(() => new Map(rows.map((r) => [r.id, r])));
  const [prev, setPrev] = useState(rows);
  if (rows !== prev) {
    setPrev(rows);
    setSeen((m) => new Map([...m, ...rows.map((r) => [r.id, r] as const)]));
  }
  const [local, setLocal] = useState<Record<string, { status: VerificationStatus; msg: string }>>({});
  const [notes, setNotes] = useState<Record<string, string>>({});
  const [error, setError] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState<string | null>(null);
  const [, start] = useTransition();

  // Sunucudan gelenler + bu oturumda işlem görüp listeden düşenler (sonucu görülebilsin).
  const shown = [...rows, ...[...seen.values()].filter((r) => local[r.id] && !rows.some((x) => x.id === r.id))];

  const act = (id: string, status: VerificationStatus) => {
    setBusy(id);
    setError((e) => ({ ...e, [id]: "" }));
    start(async () => {
      const res = await safeAction(() => setVerificationAction(id, status, notes[id] ?? ""));
      setBusy(null);
      if (!res.ok) return setError((e) => ({ ...e, [id]: errorText(t.errors, res.error) }));
      setLocal((l) => ({ ...l, [id]: { status, msg: fill(a.done, { status: a.status[status] }) } }));
      router.refresh();
    });
  };

  return (
    <ul className="space-y-3">
      {shown.map((r) => {
        const status = local[r.id]?.status ?? r.verification;
        const noteId = `note-${r.id}`;
        return (
          <li key={r.id}>
            <article aria-labelledby={`c-${r.id}`} className="rounded-box border border-line bg-paper">
              <header className="flex flex-wrap items-center justify-between gap-x-4 gap-y-1 border-b border-line px-4 py-3">
                <div className="flex min-w-0 flex-wrap items-center gap-x-3 gap-y-1">
                  <h3 id={`c-${r.id}`} className="t-head text-[16px]">
                    {r.name}
                  </h3>
                  <span className="t-narrow text-xs text-ink-2">
                    {a.kind[r.kind]} · {r.country}
                  </span>
                </div>
                <StatusChip status={status} label={a.status[status]} />
              </header>
              <div className="grid gap-x-8 gap-y-4 p-4 md:grid-cols-2">
                <dl className="grid grid-cols-2 gap-x-4 gap-y-3">
                  <Fact label={a.registered}>{f.date(r.created_at)}</Fact>
                  {r.verification_requested_at && <Fact label={a.requestedAt}>{f.date(r.verification_requested_at)}</Fact>}
                  <Fact label={a.products}>{f.int(r.product_count)}</Fact>
                  <Fact label={a.owner}>
                    {r.owner_name ?? a.missing}
                    {r.owner_email && <span className="block text-ink-2">{r.owner_email}</span>}
                    {r.owner_phone && <span className="block text-ink-2">{r.owner_phone}</span>}
                  </Fact>
                  <Fact label={a.location}>{[r.city, r.region].filter(Boolean).join(", ") || a.missing}</Fact>
                  <Fact label={a.website}>{r.website ?? a.missing}</Fact>
                  <Fact label={a.employees}>{r.employees_range ?? a.missing}</Fact>
                  <Fact label={a.founded}>{r.founded_year ?? a.missing}</Fact>
                  <Fact label={a.certs}>{r.certifications.length ? r.certifications.join(", ") : a.missing}</Fact>
                  {r.about && Object.values(r.about).some(Boolean) && (
                    <div className="col-span-2 min-w-0">
                      <dt className="t-narrow text-xs text-ink-3-text">{a.about}</dt>
                      <dd className="mt-0.5 line-clamp-3 text-sm text-ink-2">{r.about[lang] ?? r.about.es ?? r.about.en ?? r.about.tr}</dd>
                    </div>
                  )}
                </dl>
                <div className="rounded-box border border-line bg-ground p-3">
                  <h4 className="t-narrow text-xs font-semibold text-ink-2">{a.privateTitle}</h4>
                  <dl className="mt-2 grid gap-3">
                    <Fact label={a.taxId}>{r.tax_id ?? a.missing}</Fact>
                    <Fact label={a.legalName}>{r.legal_name ?? a.missing}</Fact>
                    <Fact label={a.address}>{r.address ?? a.missing}</Fact>
                    {r.verification_request_note && <Fact label={a.requestNote}>{r.verification_request_note}</Fact>}
                    {r.admin_note && <Fact label={a.previousNote}>{r.admin_note}</Fact>}
                  </dl>
                </div>
              </div>
              <footer className="border-t border-line px-4 py-3">
                <label htmlFor={noteId} className="t-narrow block text-xs text-ink-3-text">
                  {a.note} <span className="text-ink-3-text">· {a.noteHint}</span>
                </label>
                <input
                  id={noteId}
                  value={notes[r.id] ?? ""}
                  onChange={(e) => setNotes((n) => ({ ...n, [r.id]: e.target.value }))}
                  maxLength={500}
                  className={cx(inputClass(), "mt-1")}
                />
                <div className="mt-3 flex flex-wrap items-center gap-2">
                  {status !== "verified" && (
                    <Button size="sm" busy={busy === r.id} disabled={busy === r.id} onClick={() => act(r.id, "verified")}>
                      {a.approve}
                    </Button>
                  )}
                  {status !== "rejected" && (
                    <Button size="sm" variant="danger" busy={busy === r.id} disabled={busy === r.id} onClick={() => act(r.id, "rejected")}>
                      {a.reject}
                    </Button>
                  )}
                  {(status === "verified" || status === "rejected") && (
                    <Button size="sm" variant="quiet" busy={busy === r.id} disabled={busy === r.id} onClick={() => act(r.id, "pending")}>
                      {a.revert}
                    </Button>
                  )}
                  <p role="status" className="text-sm font-semibold text-ok-ink">
                    {local[r.id]?.msg}
                  </p>
                  {error[r.id] && (
                    <p role="alert" className="text-sm text-signal-ink">
                      {error[r.id]}
                    </p>
                  )}
                </div>
              </footer>
            </article>
          </li>
        );
      })}
    </ul>
  );
}
