"use client";

/* eslint-disable @next/next/no-img-element -- logo/kapak tarayıcıda küçültülüp yüklenir */
import { useActionState, useRef, useState } from "react";
import { Lock } from "lucide-react";
import { saveCompanyAction, type CompanyFormState } from "@/actions/supplier";
import type { CompanyProfile } from "@/data/types";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { errorText } from "@/i18n/errors";
import { publicUrl } from "@/data/storage";
import { browserClient } from "@/lib/supabase/browser";
import { cx } from "@/lib/cx";
import { Button } from "@/components/ui/button";
import { Field, Input, Select, Textarea } from "@/components/ui/form";
import { ErrorState } from "@/components/ui/states";
import { resizeSingle } from "./image-resize";
import { LangTabs, TEXT_LANGS, type TextLang } from "./lang-tabs";

export type CompanyFormText = Pick<Dict, "sellerCompany" | "sellerForm" | "errors" | "common">;

/**
 * Şirket profili: vitrin alanları (companies) + özel alanlar (company_private). Denetimli alanlar,
 * sunucu eylemiyle kaydedilir. Logo/kapak tarayıcıda küçültülüp `company/<company_id>/…`'a yüklenir;
 * yol gizli alanla kayda gider (eski dosyayı veri katmanı siler).
 */
export function CompanyForm({
  lang,
  t,
  profile,
  provinces,
  ports,
  employeeRanges,
}: {
  lang: Lang;
  t: CompanyFormText;
  profile: CompanyProfile;
  provinces: readonly string[];
  ports: { code: string; name: string }[];
  employeeRanges: string[];
}) {
  const c = t.sellerCompany;
  const [state, action, pending] = useActionState<CompanyFormState, FormData>(saveCompanyAction, { status: "idle" });
  const co = profile.company;
  const pv = profile.private;
  const [v, setV] = useState({
    name: co.name,
    region: co.region ?? "",
    city: co.city ?? "",
    founded_year: co.founded_year ? String(co.founded_year) : "",
    employees_range: co.employees_range ?? "",
    export_since: co.export_since ? String(co.export_since) : "",
    certifications: co.certifications.join(", "),
    main_port: co.main_port ?? "",
    website: co.website ?? "",
    tax_id: pv?.tax_id ?? "",
    legal_name: pv?.legal_name ?? "",
    address: pv?.address ?? "",
  });
  const [about, setAbout] = useState<Record<TextLang, string>>({ tr: co.about.tr ?? "", es: co.about.es ?? "", en: co.about.en ?? "" });
  const [logo, setLogo] = useState<string | null>(co.logo_path);
  const [cover, setCover] = useState<string | null>(co.cover_path);
  // logo ve kapak ayrı bayrak: biri bitince Kaydet diğeri sürerken açılmasın (eski cover_path gitmesin)
  const [logoBusy, setLogoBusy] = useState(false);
  const [coverBusy, setCoverBusy] = useState(false);
  const uploading = logoBusy || coverBusy;
  const set = (k: keyof typeof v) => (e: { target: { value: string } }) => setV({ ...v, [k]: e.target.value });
  const err = state.fields ?? {};
  const msg = (k: keyof typeof err) => (err[k] ? t.sellerForm.err[err[k]!] : undefined);

  return (
    <form action={action} noValidate className="flex flex-col gap-5 pb-24 lg:pb-6">
      <input type="hidden" name="lang" value={lang} />
      <input type="hidden" name="logo_path" value={logo ?? ""} />
      <input type="hidden" name="cover_path" value={cover ?? ""} />
      {state.status === "error" && state.code && (
        <ErrorState title={state.code === "invalid_input" ? t.sellerForm.errorSummary : errorText(t.errors, state.code)} />
      )}

      <section className="rounded-box border border-line bg-paper p-4 sm:p-5">
        <h2 className="t-head text-[15px]">{c.publicSection}</h2>
        <p className="mt-0.5 text-xs text-ink-3-text">{c.publicHint}</p>

        <div className="mt-4 grid gap-4 sm:grid-cols-[160px_minmax(0,1fr)]">
          <MediaPicker
            label={c.logo}
            hint={c.logoHint}
            path={logo}
            onPath={setLogo}
            onBusy={setLogoBusy}
            companyId={co.id}
            kind="logo"
            t={c}
            className="aspect-square w-full max-w-40"
          />
          <MediaPicker
            label={c.cover}
            hint={c.coverHint}
            path={cover}
            onPath={setCover}
            onBusy={setCoverBusy}
            companyId={co.id}
            kind="cover"
            t={c}
            className="aspect-[4/1] w-full"
          />
        </div>

        <div className="mt-4 grid gap-3 sm:grid-cols-2">
          <Field id="co-name" label={c.name} error={msg("name")} className="sm:col-span-2">
            <Input id="co-name" name="name" value={v.name} onChange={set("name")} maxLength={120} required invalid={Boolean(err.name)} />
          </Field>
          <Field id="co-region" label={c.region}>
            <Select id="co-region" name="region" value={v.region} onChange={set("region")}>
              <option value="">—</option>
              {provinces.map((p) => (
                <option key={p} value={p}>
                  {p}
                </option>
              ))}
            </Select>
          </Field>
          <Field id="co-city" label={c.city} optional={t.common.optional}>
            <Input id="co-city" name="city" value={v.city} onChange={set("city")} maxLength={80} />
          </Field>
        </div>

        <div className="mt-4">
          <p className="mb-1 text-sm font-medium">{c.about}</p>
          <LangTabs
            label={c.about}
            names={t.sellerForm.langNames}
            filled={Object.fromEntries(TEXT_LANGS.map((l) => [l, about[l].trim() !== ""])) as Record<TextLang, boolean>}
            requiredLabel={t.sellerForm.langRequired}
            missingLabel={t.sellerForm.langMissing}
            invalid={err.about ? { tr: true, es: true, en: true } : undefined}
          >
            {(l) => (
              <Field id={`about-${l}`} label={`${c.about} · ${l.toUpperCase()}`} hint={c.aboutHint} error={msg("about")}>
                <Textarea id={`about-${l}`} name={`about_${l}`} lang={l} rows={5} maxLength={2000} value={about[l]} onChange={(e) => setAbout({ ...about, [l]: e.target.value })} />
              </Field>
            )}
          </LangTabs>
        </div>

        <div className="mt-4 grid grid-cols-2 gap-3 sm:grid-cols-3">
          <Field id="co-founded" label={c.founded} error={msg("founded_year")} optional={t.common.optional}>
            <Input id="co-founded" name="founded_year" value={v.founded_year} onChange={set("founded_year")} inputMode="numeric" maxLength={4} className="t-data" invalid={Boolean(err.founded_year)} />
          </Field>
          <Field id="co-export" label={c.exportSince} error={msg("export_since")} optional={t.common.optional}>
            <Input id="co-export" name="export_since" value={v.export_since} onChange={set("export_since")} inputMode="numeric" maxLength={4} className="t-data" invalid={Boolean(err.export_since)} />
          </Field>
          <Field id="co-emp" label={c.employees} className="col-span-2 sm:col-span-1">
            <Select id="co-emp" name="employees_range" value={v.employees_range} onChange={set("employees_range")}>
              <option value="">—</option>
              {employeeRanges.map((r) => (
                <option key={r} value={r}>
                  {r}
                </option>
              ))}
            </Select>
          </Field>
          <Field id="co-port" label={c.mainPort}>
            <Select id="co-port" name="main_port" value={v.main_port} onChange={set("main_port")}>
              <option value="">—</option>
              {ports.map((p) => (
                <option key={p.code} value={p.code}>
                  {p.name} · {p.code}
                </option>
              ))}
            </Select>
          </Field>
          <Field id="co-web" label={c.website} error={msg("website")} optional={t.common.optional} className="col-span-2">
            <Input id="co-web" name="website" value={v.website} onChange={set("website")} inputMode="url" autoComplete="url" maxLength={200} invalid={Boolean(err.website)} placeholder="https://" />
          </Field>
          <Field id="co-certs" label={c.certifications} hint={c.certHint} error={msg("certifications")} optional={t.common.optional} className="col-span-2 sm:col-span-3">
            <Input id="co-certs" name="certifications" value={v.certifications} onChange={set("certifications")} maxLength={600} invalid={Boolean(err.certifications)} />
          </Field>
        </div>
      </section>

      <section className="rounded-box border border-line bg-paper p-4 sm:p-5">
        <h2 className="t-head flex items-center gap-2 text-[15px]">
          <Lock aria-hidden className="size-4 text-ink-2" />
          {c.privateSection}
        </h2>
        <p className="mt-0.5 text-xs text-ink-2" data-testid="private-note">
          {c.privateNote}
        </p>
        <div className="mt-4 grid gap-3 sm:grid-cols-2">
          <Field id="co-legal" label={c.legalName} error={msg("legal_name")}>
            <Input id="co-legal" name="legal_name" value={v.legal_name} onChange={set("legal_name")} maxLength={200} invalid={Boolean(err.legal_name)} />
          </Field>
          <Field id="co-tax" label={c.taxId} error={msg("tax_id")}>
            <Input id="co-tax" name="tax_id" value={v.tax_id} onChange={set("tax_id")} maxLength={40} className="t-data" invalid={Boolean(err.tax_id)} />
          </Field>
          <Field id="co-address" label={c.address} error={msg("address")} className="sm:col-span-2">
            <Textarea id="co-address" name="address" value={v.address} onChange={set("address")} rows={2} maxLength={400} />
          </Field>
        </div>
      </section>

      <div
        data-dock
        className={cx(
          "z-20 flex items-center gap-3 border-line bg-paper p-3",
          "max-lg:fixed max-lg:inset-x-0 max-lg:bottom-[calc(3.5rem+env(safe-area-inset-bottom))] max-lg:border-t",
          "lg:rounded-box lg:border",
        )}
      >
        <Button type="submit" size="md" disabled={pending || uploading} busy={pending} className="max-lg:flex-1">
          {pending ? c.saving : c.save}
        </Button>
      </div>
    </form>
  );
}

function MediaPicker({
  label,
  hint,
  path,
  onPath,
  onBusy,
  companyId,
  kind,
  t,
  className,
}: {
  label: string;
  hint: string;
  path: string | null;
  onPath: (p: string | null) => void;
  onBusy: (b: boolean) => void;
  companyId: string;
  kind: "logo" | "cover";
  t: Dict["sellerCompany"];
  className?: string;
}) {
  const input = useRef<HTMLInputElement>(null);
  const [state, setState] = useState<"idle" | "busy" | "error">("idle");
  async function upload(file: File) {
    setState("busy");
    onBusy(true);
    try {
      const out = kind === "logo" ? await resizeSingle(file, 400, 60 * 1024) : await resizeSingle(file, 1600, 260 * 1024);
      const p = `${companyId}/${kind}-${Date.now().toString(36)}.jpg`;
      const r = await browserClient().storage.from("company").upload(p, out.blob, { contentType: "image/jpeg", cacheControl: "31536000" });
      if (r.error) throw r.error;
      onPath(p);
      setState("idle");
    } catch {
      setState("error");
    } finally {
      onBusy(false);
    }
  }
  return (
    <div className="min-w-0">
      <p className="mb-1 text-sm font-medium">{label}</p>
      <div className={cx("relative overflow-hidden rounded-box border border-line bg-ground", className)}>
        {path ? (
          <img src={publicUrl("company", path)} alt="" className="size-full object-cover" data-testid={`${kind}-preview`} />
        ) : (
          <span aria-hidden className="absolute inset-0" />
        )}
        {state === "busy" && <span className="t-narrow absolute inset-x-0 bottom-0 bg-paper/90 px-2 py-1 text-xs text-ink-2">{t.uploading}</span>}
      </div>
      <div className="mt-1.5 flex flex-wrap items-center gap-2">
        <button
          type="button"
          onClick={() => input.current?.click()}
          disabled={state === "busy"}
          className="h-11 rounded-box border border-line bg-paper px-3 text-sm font-semibold text-sea hover:border-sea disabled:opacity-50 lg:h-8"
        >
          {path ? t.replace : t.upload}
        </button>
        {path && (
          <button type="button" onClick={() => onPath(null)} className="h-11 rounded-box px-2 text-sm text-signal-ink hover:bg-ground lg:h-8">
            {t.remove}
          </button>
        )}
        <input
          ref={input}
          type="file"
          accept="image/jpeg,image/png,image/webp"
          className="sr-only"
          tabIndex={-1}
          aria-hidden
          data-testid={`${kind}-input`}
          onChange={(e) => {
            const file = e.target.files?.[0];
            if (file) void upload(file);
            e.target.value = "";
          }}
        />
      </div>
      <p className="mt-1 text-xs text-ink-3-text">{state === "error" ? <span className="text-signal-ink">{t.uploadFailed}</span> : hint}</p>
    </div>
  );
}
