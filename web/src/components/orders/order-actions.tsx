"use client";

import { useId, useRef, useState, useTransition, type FormEvent, type ReactNode } from "react";
import { useRouter } from "next/navigation";
import { Check, Paperclip, Star, X } from "lucide-react";
import { advanceOrderAction, confirmPaymentAction, reportPaymentAction, submitReviewAction } from "@/actions/orders";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { errorText } from "@/i18n/errors";
import { fmt } from "@/i18n/format";
import { fill } from "@/i18n/l10n";
import type { CompanyKind, OrderStatus, Payment, PaymentMethod } from "@/data/types";
import { cx } from "@/lib/cx";
import { safeAction } from "@/lib/safe-action";
import { Button } from "@/components/ui/button";
import { Field, Input, InputWithSuffix, Textarea } from "@/components/ui/form";
import type { OrderUi } from "./flow";
import { parseNum, toInput } from "./num";
import { DOC_ACCEPT, checkDoc, uploadOrderDoc } from "./upload";

const METHODS: PaymentMethod[] = ["zelle", "usdt", "wire", "cash_usd", "other"];

export type OrderActionsText = Pick<Dict, "order" | "errors" | "common">;

type Panel = "step" | "pay" | "deliver" | "review" | null;

/**
 * Siparişin "Siguiente paso" paneli: role ve duruma göre yalnız geçerli eylemler (orderUi).
 * Mobilde düğmeler altta sabit, formlar alttan açılan katmanda; masaüstünde panel içinde.
 */
export function OrderActions({
  orderId,
  number,
  role,
  status,
  ui,
  balance,
  pendingPayments,
  nextText,
  brandName,
  lang,
  t,
}: {
  orderId: string;
  number: string;
  role: CompanyKind;
  status: OrderStatus;
  ui: OrderUi;
  balance: number;
  pendingPayments: Payment[];
  nextText: string;
  brandName: string;
  lang: Lang;
  t: OrderActionsText;
}) {
  const to = t.order;
  const router = useRouter();
  const uid = useId();
  const [panel, setPanel] = useState<Panel>(null);
  const [busy, start] = useTransition();
  const [phase, setPhase] = useState<"idle" | "uploading" | "sending">("idle");
  const [error, setError] = useState<string | null>(null);
  const [done, setDone] = useState<string | null>(null);
  const dialogRef = useRef<HTMLDialogElement>(null);
  const f = fmt(lang);

  const failText = (text: string) => {
    setError(text);
    setPhase("idle");
  };
  const fail = (code: string) => failText(errorText(t.errors, code));
  const succeed = (msg: string) => {
    setPanel(null);
    setError(null);
    setPhase("idle");
    setDone(msg);
    router.refresh();
  };

  /** İsteğe bağlı dosyayı yükler; hata metnini döndürür ya da yol. */
  async function maybeUpload(file: File | null, required: boolean): Promise<{ path: string | null } | { err: string }> {
    if (!file || file.size === 0) return required ? { err: to.form.fileRequired } : { path: null };
    const bad = checkDoc(file);
    if (bad) return { err: to.form[bad] };
    setPhase("uploading");
    try {
      return { path: await uploadOrderDoc(orderId, file) };
    } catch {
      return { err: errorText(t.errors, "upload_failed") };
    }
  }

  // ── tedarikçi adımı (advance_order) ──
  function submitStep(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const step = ui.supplierStep;
    if (!step) return;
    const fd = new FormData(e.currentTarget);
    const vessel = String(fd.get("vessel") ?? "").trim();
    const bl = String(fd.get("bl") ?? "").trim();
    if (step === "shipped" && (!vessel || !bl)) return setError(to.form.vesselRequired);
    start(async () => {
      setError(null);
      const up = await maybeUpload(fd.get("file") as File | null, step === "proforma_sent");
      if ("err" in up) return failText(up.err);
      setPhase("sending");
      const res = await safeAction(() => advanceOrderAction({
        order_id: orderId,
        status: step,
        note: String(fd.get("note") ?? ""),
        attachment_path: up.path,
        vessel: vessel || null,
        bl_number: bl || null,
      }));
      if (!res.ok) return fail(res.error);
      succeed(to.status[step]);
    });
  }

  // ── alıcı: teslim alındı ──
  function submitDeliver(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const fd = new FormData(e.currentTarget);
    start(async () => {
      setPhase("sending");
      const res = await safeAction(() => advanceOrderAction({ order_id: orderId, status: "delivered", note: String(fd.get("note") ?? "") }));
      if (!res.ok) return fail(res.error);
      succeed(to.status.delivered);
    });
  }

  // ── alıcı: ödeme bildir ──
  const [method, setMethod] = useState<PaymentMethod>("zelle");
  const [amount, setAmount] = useState(() => (balance > 0 ? toInput(Math.round(balance * 100) / 100, lang, 2) : ""));
  // report_payment'ın idempotans anahtarı yok: aynı tutar + referansla art arda gönderimi istemcide engelle
  // (gönderilmiş ya da ağ kopmasıyla belirsiz kalmış anahtarlar; sunucu açıkça reddederse anahtar silinir).
  const sentPayments = useRef(new Set<string>());
  const payKey = (amt: number, ref: string) => `${amt.toFixed(2)}|${ref.trim().toLowerCase()}`;
  function submitPay(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (working) return;
    const fd = new FormData(e.currentTarget);
    const amt = Math.round(parseNum(amount, lang) * 100) / 100;
    if (!(amt > 0)) return setError(to.pay.amountError);
    const reference = String(fd.get("reference") ?? "");
    const key = payKey(amt, reference);
    const listed = pendingPayments.some((p) => payKey(p.amount_usd, p.reference) === key);
    if (sentPayments.current.has(key) || listed) return setError(to.pay.duplicate);
    sentPayments.current.add(key);
    start(async () => {
      setError(null);
      const up = await maybeUpload(fd.get("file") as File | null, false);
      if ("err" in up) {
        sentPayments.current.delete(key);
        return failText(up.err);
      }
      setPhase("sending");
      const res = await safeAction(() =>
        reportPaymentAction({ order_id: orderId, method, amount_usd: amt, reference, proof_path: up.path }),
      );
      if (!res.ok) {
        if ("network" in res) {
          // istek sunucuya ulaşmış olabilir: listeyi tazele, anahtar kilitli kalsın
          router.refresh();
          return failText(to.pay.uncertain);
        }
        sentPayments.current.delete(key);
        return fail(res.error);
      }
      succeed(to.status.payment_reported);
    });
  }

  // ── tedarikçi: ödemeyi onayla ──
  function confirm(paymentId: string) {
    start(async () => {
      setError(null);
      setPhase("sending");
      const res = await safeAction(() => confirmPaymentAction(paymentId));
      if (!res.ok) return fail(res.error);
      succeed(to.status.payment_confirmed);
    });
  }

  // ── değerlendirme ──
  const [rating, setRating] = useState(0);
  function submitReview(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (!rating) return setError(to.review.ratingRequired);
    const fd = new FormData(e.currentTarget);
    start(async () => {
      setPhase("sending");
      const res = await safeAction(() => submitReviewAction(orderId, rating, String(fd.get("comment") ?? "")));
      if (!res.ok) return fail(res.error);
      succeed(to.review.yours);
    });
  }

  // ── iptal ──
  function submitCancel(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const fd = new FormData(e.currentTarget);
    const note = String(fd.get("reason") ?? "").trim();
    if (!note) return setError(to.cancel.reasonRequired);
    start(async () => {
      setPhase("sending");
      const res = await safeAction(() => advanceOrderAction({ order_id: orderId, status: "cancelled", note }));
      if (!res.ok) return fail(res.error);
      dialogRef.current?.close();
      succeed(to.status.cancelled);
    });
  }

  const msg = error;
  const working = busy || phase !== "idle";
  const workLabel = phase === "uploading" ? to.form.uploading : to.form.sending;

  function open(p: Panel) {
    setError(null);
    setDone(null);
    // tutar her açılışta güncel kalana göre (sayfa canlı tazelenirken bileşen durumu korunur)
    if (p === "pay") setAmount(balance > 0 ? toInput(Math.round(balance * 100) / 100, lang, 2) : "");
    if (p === "review") setRating(0);
    setPanel(p);
  }

  const buttons: ReactNode[] = [];
  if (ui.supplierStep)
    buttons.push(
      <Button key="step" onClick={() => open("step")} className="flex-1 lg:flex-none">
        {to.actions[ui.supplierStep]}
      </Button>,
    );
  if (ui.pay)
    buttons.push(
      <Button key="pay" variant={ui.pay === "first" ? "primary" : "secondary"} onClick={() => open("pay")} className="flex-1 lg:flex-none">
        {ui.pay === "first" ? to.actions.pay : to.actions.payMore}
      </Button>,
    );
  if (ui.deliver)
    buttons.push(
      <Button key="deliver" onClick={() => open("deliver")} className="flex-1 lg:flex-none">
        {to.actions.delivered}
      </Button>,
    );
  if (ui.review)
    buttons.push(
      <Button key="review" onClick={() => open("review")} className="flex-1 lg:flex-none">
        {to.actions.review}
      </Button>,
    );
  if (ui.cancel)
    buttons.push(
      <Button
        key="cancel"
        variant="danger"
        onClick={() => {
          setError(null);
          dialogRef.current?.showModal();
        }}
        className="lg:ml-auto"
      >
        {to.actions.cancel}
      </Button>,
    );

  const sheet = (title: string, body: ReactNode) => (
    <div
      role="region"
      aria-label={title}
      data-dock
      className="mt-3 border-t border-line pt-3 max-lg:fixed max-lg:inset-x-0 max-lg:bottom-[calc(3.5rem+env(safe-area-inset-bottom))] max-lg:z-30 max-lg:mt-0 max-lg:max-h-[80dvh] max-lg:overflow-y-auto max-lg:bg-paper max-lg:px-4 max-lg:pb-4 max-lg:shadow-pop"
    >
      <div className="flex items-center justify-between gap-2">
        <h3 className="t-head text-[15px]">{title}</h3>
        <button type="button" onClick={() => setPanel(null)} aria-label={to.form.close} className="-mr-2 flex size-11 items-center justify-center rounded-tag text-ink-2 hover:bg-ground lg:-mr-1 lg:size-8">
          <X aria-hidden className="size-4" />
        </button>
      </div>
      {body}
    </div>
  );

  const fileField = (label: string, required = false) => (
    <Field id={`${uid}-file`} label={label} optional={required ? undefined : t.common.optional}>
      <span className="flex items-center gap-2 rounded-box border border-dashed border-ink-3 bg-ground px-3 py-2">
        <Paperclip aria-hidden className="size-4 shrink-0 text-ink-2" />
        <input id={`${uid}-file`} name="file" type="file" accept={DOC_ACCEPT} required={required} className="min-w-0 flex-1 text-sm file:mr-3 file:cursor-pointer file:rounded-box file:border file:border-line file:bg-paper file:px-2 file:py-1 file:text-sm file:font-semibold" />
      </span>
    </Field>
  );
  const errorLine = msg && (
    <p role="alert" className="text-sm text-signal-ink">
      {msg}
    </p>
  );
  const submitBtn = (label: string, variant: "primary" | "danger" = "primary") => (
    <Button type="submit" variant={variant} busy={working} disabled={working} className="max-sm:w-full">
      {working ? workLabel : label}
    </Button>
  );

  return (
    <section
      aria-labelledby={`${uid}-h`}
      data-role={role}
      data-status={status}
      className="rounded-box border border-ink-3 bg-paper px-3 py-3 sm:px-4"
    >
      <div className="flex flex-wrap items-baseline justify-between gap-x-3">
        <h2 id={`${uid}-h`} className="t-head text-[15px]">
          {to.actionsTitle}
        </h2>
        <p className="t-data text-xs text-ink-3-text">{to.liveNote}</p>
      </div>
      <p className="mt-1 text-[15px] font-semibold">{nextText}</p>
      {done && (
        <p role="status" className="t-data mt-1 flex items-center gap-1 text-sm font-semibold text-ok-ink">
          <Check aria-hidden className="size-4" />
          {done}
        </p>
      )}

      {/* tedarikçi: bildirilen ödemeler */}
      {ui.confirmPayments && (
        <div className="mt-3">
          <ul className="divide-y divide-line rounded-box border border-line">
            {pendingPayments.map((p) => (
              <li key={p.id} className="flex flex-wrap items-center justify-between gap-2 px-3 py-2">
                <p className="t-data min-w-0 text-sm">
                  <span className="font-semibold">{f.usd(p.amount_usd)}</span>
                  <span className="text-ink-2"> · {to.pay.methods[p.method]}</span>
                  {p.reference && <span className="text-ink-2"> · {fill(to.pay.ref, { ref: p.reference })}</span>}
                  <span className="block text-xs text-ink-3-text">
                    {fill(to.pay.reportedOn, { date: f.date(p.reported_at) })}
                    {p.proof_url && (
                      <>
                        {" · "}
                        <a href={p.proof_url} target="_blank" rel="noopener noreferrer" className="font-semibold text-sea underline-offset-2 hover:underline">
                          {to.pay.proofLink}
                        </a>
                      </>
                    )}
                  </span>
                </p>
                <Button size="sm" busy={working} disabled={working} onClick={() => confirm(p.id)}>
                  {to.actions.confirmPayment}
                </Button>
              </li>
            ))}
          </ul>
          <p className="mt-1.5 text-xs text-ink-2">{to.pay.confirmNote}</p>
        </div>
      )}

      {buttons.length > 0 ? (
        <div data-dock className="mt-3 flex flex-wrap gap-2 max-lg:fixed max-lg:inset-x-0 max-lg:bottom-[calc(3.5rem+env(safe-area-inset-bottom))] max-lg:z-20 max-lg:mt-0 max-lg:flex-nowrap max-lg:border-t max-lg:border-line max-lg:bg-paper max-lg:px-4 max-lg:py-2.5">
          {buttons}
        </div>
      ) : (
        !ui.confirmPayments && <p className="mt-1 text-sm text-ink-2">{to.waiting}</p>
      )}
      {!panel && errorLine && <div className="mt-2">{errorLine}</div>}

      {panel === "step" &&
        ui.supplierStep &&
        sheet(
          to.actions[ui.supplierStep],
          <form onSubmit={submitStep} noValidate className="mt-2 grid gap-3">
            <p className="text-sm text-ink-2">{to.hints[ui.supplierStep]}</p>
            {ui.supplierStep === "shipped" && (
              <div className="grid gap-3 sm:grid-cols-2">
                <Field id={`${uid}-vessel`} label={to.form.vessel}>
                  <Input id={`${uid}-vessel`} name="vessel" required maxLength={120} />
                </Field>
                <Field id={`${uid}-bl`} label={to.form.bl}>
                  <Input id={`${uid}-bl`} name="bl" required maxLength={60} className="t-data" />
                </Field>
              </div>
            )}
            {(ui.supplierStep === "proforma_sent" || ui.supplierStep === "shipped" || ui.supplierStep === "in_customs") &&
              fileField(ui.supplierStep === "proforma_sent" ? to.form.file : to.form.fileOptional, ui.supplierStep === "proforma_sent")}
            <Field id={`${uid}-note`} label={to.form.note} optional={t.common.optional}>
              <Textarea id={`${uid}-note`} name="note" rows={2} maxLength={2000} className="min-h-16" />
            </Field>
            {errorLine}
            <div>{submitBtn(to.actions[ui.supplierStep])}</div>
          </form>,
        )}

      {panel === "pay" &&
        sheet(
          to.pay.title,
          <form onSubmit={submitPay} noValidate className="mt-2 grid gap-3">
            <fieldset>
              <legend className="text-sm font-medium">{to.pay.method}</legend>
              <div className="mt-1 grid grid-cols-2 gap-1 sm:grid-cols-5">
                {METHODS.map((m) => (
                  <label
                    key={m}
                    className={cx(
                      "flex min-h-10 cursor-pointer items-center gap-2 rounded-box border px-2.5 text-sm",
                      method === m ? "border-sea bg-sea-wash font-semibold" : "border-line hover:border-ink-3",
                    )}
                  >
                    <input type="radio" name="method" value={m} checked={method === m} onChange={() => setMethod(m)} className="size-4 accent-sea" />
                    {to.pay.methods[m]}
                  </label>
                ))}
              </div>
              <p className="mt-1.5 border-l-2 border-tag pl-2 text-xs text-ink-2">{to.pay.methodNotes[method]}</p>
            </fieldset>
            <div className="grid gap-3 sm:grid-cols-2">
              <Field id={`${uid}-amt`} label={to.pay.amount} hint={fill(to.pay.amountHint, { balance: f.usd(Math.max(0, balance)) })}>
                <InputWithSuffix id={`${uid}-amt`} suffix="USD" inputMode="decimal" value={amount} onChange={(e) => setAmount(e.target.value)} />
              </Field>
              <Field id={`${uid}-ref`} label={to.pay.reference} hint={to.pay.referenceHint} optional={t.common.optional}>
                <Input id={`${uid}-ref`} name="reference" maxLength={200} className="t-data" />
              </Field>
            </div>
            {fileField(to.pay.proof)}
            <p className="rounded-box bg-ground px-3 py-2 text-xs text-ink-2">{fill(to.pay.platformNote, { brand: brandName })}</p>
            {errorLine}
            <div>{submitBtn(to.pay.submit)}</div>
          </form>,
        )}

      {panel === "deliver" &&
        sheet(
          to.actions.delivered,
          <form onSubmit={submitDeliver} noValidate className="mt-2 grid gap-3">
            <p className="text-sm text-ink-2">{to.hints.delivered}</p>
            <Field id={`${uid}-dnote`} label={to.form.note} optional={t.common.optional}>
              <Textarea id={`${uid}-dnote`} name="note" rows={2} maxLength={2000} className="min-h-16" />
            </Field>
            {errorLine}
            <div>{submitBtn(to.actions.delivered)}</div>
          </form>,
        )}

      {panel === "review" &&
        sheet(
          to.review.title,
          <form onSubmit={submitReview} noValidate className="mt-2 grid gap-3">
            <fieldset>
              <legend className="text-sm font-medium">{to.review.rating}</legend>
              <div className="mt-1 flex gap-1">
                {[1, 2, 3, 4, 5].map((n) => (
                  <label
                    key={n}
                    title={fill(to.review.stars.other, { n })}
                    className="flex size-10 cursor-pointer items-center justify-center rounded-box border border-line hover:border-ink-3 has-[:focus-visible]:outline-2 has-[:focus-visible]:outline-sea"
                  >
                    <input type="radio" name="rating" value={n} checked={rating === n} onChange={() => setRating(n)} className="sr-only" />
                    <Star aria-hidden className={cx("size-5", n <= rating ? "fill-tag text-tag-deep" : "text-ink-3")} />
                    <span className="sr-only">{fill(to.review.stars.other, { n })}</span>
                  </label>
                ))}
                {rating > 0 && <span className="t-data self-center pl-2 text-sm font-semibold">{fill(to.review.stars.other, { n: rating })}</span>}
              </div>
            </fieldset>
            <Field id={`${uid}-cm`} label={to.review.comment} hint={to.review.commentHint} optional={t.common.optional}>
              <Textarea id={`${uid}-cm`} name="comment" rows={3} maxLength={2000} />
            </Field>
            {errorLine}
            <div>{submitBtn(to.review.submit)}</div>
          </form>,
        )}

      {/* iptal onayı */}
      <dialog
        ref={dialogRef}
        aria-labelledby={`${uid}-ct`}
        className="m-auto w-[min(92vw,460px)] rounded-box border border-ink-3 bg-paper p-0 text-ink shadow-pop backdrop:bg-ink/40"
      >
        <form onSubmit={submitCancel} noValidate className="grid gap-3 p-4">
          <h2 id={`${uid}-ct`} className="t-head text-[17px]">
            {fill(to.cancel.title, { n: number })}
          </h2>
          <p className="text-sm text-ink-2">{to.cancel.text}</p>
          <Field id={`${uid}-reason`} label={to.cancel.reason}>
            <Textarea id={`${uid}-reason`} name="reason" rows={3} required maxLength={2000} />
          </Field>
          {errorLine}
          <div className="flex flex-wrap justify-end gap-2">
            <Button variant="quiet" onClick={() => dialogRef.current?.close()}>
              {to.cancel.keep}
            </Button>
            {submitBtn(to.cancel.confirm, "danger")}
          </div>
        </form>
      </dialog>
    </section>
  );
}
