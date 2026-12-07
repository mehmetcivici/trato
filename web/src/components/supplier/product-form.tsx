"use client";

import { useActionState, useEffect, useMemo, useState, type ReactNode } from "react";
import { Plus, Trash2 } from "lucide-react";
import { dutyLookupAction, saveProductAction, type ProductFormState } from "@/actions/supplier";
import type { DutyLookup, ProductStatus } from "@/data/types";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { errorText } from "@/i18n/errors";
import { fmt } from "@/i18n/format";
import { fill, plural } from "@/i18n/l10n";
import { qtyShort, unitShort } from "@/i18n/labels";
import { Button } from "@/components/ui/button";
import { Checkbox, Field, Input, InputWithSuffix, Select, Textarea } from "@/components/ui/form";
import { ErrorState } from "@/components/ui/states";
import { cx } from "@/lib/cx";
import { ImageManager, itemFromPath, type ImageItem } from "./image-manager";
import { LangTabs, TEXT_LANGS, type TextLang } from "./lang-tabs";
import {
  MAX_IMAGES,
  MAX_SPECS,
  MAX_TIERS,
  UNITS,
  USABLE_CBM_40HC,
  checkTiers,
  containerFit,
  normalizeHs,
  parseDecimal,
  type FieldCode,
  type ProductDraft,
  type ProductField,
} from "./product-rules";
import { safeAction } from "@/lib/safe-action";

export type ProductFormText = Pick<Dict, "sellerForm" | "seller" | "units" | "errors" | "common" | "landed">;

type Row = { key: string };
type TierRow = Row & ProductDraft["tiers"][number];
type SpecRow = Row & ProductDraft["specs"][number];

let seq = 0;
const k = () => `r${++seq}`;

/**
 * Ürün oluştur/düzenle. Tüm alanlar denetimli (React 19 form sıfırlaması kullanıcı girdisini silmesin)
 * ve adlandırılmış: gönderim FormData ile sunucu eylemine gider; doğrulama orada bağlayıcıdır.
 * İstemci yalnız canlı ipucu verir (kademe sırası, konteyner sığma, GTİP → vergi oranı).
 */
export function ProductForm({
  lang,
  t,
  companyId,
  categories,
  ports,
  initial,
  aside,
  notice,
}: {
  lang: Lang;
  t: ProductFormText;
  companyId: string;
  categories: { id: string; name: string; hs_chapter: string | null }[];
  ports: { code: string; name: string }[];
  initial: ProductDraft & { id: string | null; status: ProductStatus };
  /** Sunucuda çizilen kayıtlı maliyet önizlemesi (yalnız kayıtlı üründe) */
  aside?: ReactNode;
  notice?: ReactNode;
}) {
  const f = t.sellerForm;
  const nf = fmt(lang);
  const [state, action, pending] = useActionState<ProductFormState, FormData>(saveProductAction, { status: "idle" });

  const [title, setTitle] = useState(initial.title);
  const [desc, setDesc] = useState(initial.description);
  const [category, setCategory] = useState(initial.category);
  const [hs, setHs] = useState(initial.hs_code);
  const [unit, setUnit] = useState(initial.unit);
  const [moq, setMoq] = useState(initial.moq);
  const [port, setPort] = useState(initial.fob_port);
  const [lead, setLead] = useState(initial.lead_time);
  const [sample, setSample] = useState(initial.sample);
  const [upc, setUpc] = useState(initial.upc);
  const [cbm, setCbm] = useState(initial.carton_cbm);
  const [kg, setKg] = useState(initial.carton_kg);
  const [tiers, setTiers] = useState<TierRow[]>(() =>
    (initial.tiers.length ? initial.tiers : [{ qty: initial.moq, price: "" }]).map((x) => ({ ...x, key: k() })),
  );
  const [specs, setSpecs] = useState<SpecRow[]>(() => initial.specs.map((x) => ({ ...x, key: k() })));
  const [images, setImages] = useState<ImageItem[]>(() => initial.images.map(itemFromPath));

  const err = (state.fields ?? {}) as Partial<Record<ProductField, FieldCode>>;
  const msg = (c?: FieldCode) => (c ? f.err[c] : undefined);
  const us = unitShort(t.units, unit as keyof Dict["units"]);
  const moqN = parseDecimal(moq, lang);

  // Canlı kademe denetimi: kullanıcı yazarken; sunucu hatası gelince onunla birleşir
  const liveTiers = useMemo(() => checkTiers(tiers, moqN, lang), [tiers, moqN, lang]);
  const tierIssues = (i: number) => [...new Set([...(liveTiers[i] ?? []), ...(state.tiers?.[i] ?? [])])];

  // Kaydedilmemiş değişiklik var mı (maliyet önizlemesi "eski" uyarısı + sayfadan çıkış uyarısı)
  const snapshot = JSON.stringify([title, desc, category, hs, unit, moq, port, lead, sample, upc, cbm, kg,
    tiers.map(({ qty, price }) => [qty, price]), specs.map(({ k: kk, v }) => [kk, v]), images.map((x) => x.path)]);
  const [first] = useState(snapshot);
  const dirty = snapshot !== first;
  const busyImages = images.some((x) => x.status === "resizing" || x.status === "uploading");
  useEffect(() => {
    if (!dirty || pending) return;
    const h = (e: BeforeUnloadEvent) => e.preventDefault();
    window.addEventListener("beforeunload", h);
    return () => window.removeEventListener("beforeunload", h);
  }, [dirty, pending]);

  // GTİP → vergi oranı (sunucudan; 400 ms gecikmeli)
  const [duty, setDuty] = useState<{ d: DutyLookup | null; loading: boolean; error: boolean; hs: string }>({ d: null, loading: false, error: false, hs: "" });
  const hsNorm = normalizeHs(hs);
  const hsValid = /^[0-9]{4,12}$/.test(hsNorm);
  useEffect(() => {
    if (!category && !hsValid) return;
    let live = true;
    const timer = setTimeout(async () => {
      setDuty((x) => ({ ...x, loading: true }));
      const res = await safeAction(() => dutyLookupAction(hsValid ? hsNorm : "", category));
      if (!live) return;
      setDuty(res.ok ? { d: res.value, loading: false, error: false, hs: hsNorm } : { d: null, loading: false, error: true, hs: hsNorm });
    }, 400);
    return () => {
      live = false;
      clearTimeout(timer);
    };
  }, [hsNorm, hsValid, category]);

  const filled = (o: Record<TextLang, string>) =>
    Object.fromEntries(TEXT_LANGS.map((l) => [l, o[l].trim() !== ""])) as Record<TextLang, boolean>;
  const titleFilled = filled(title);
  const missing = TEXT_LANGS.filter((l) => l !== "tr" && !titleFilled[l]);
  const fallbackLang = titleFilled.es ? "es" : titleFilled.en ? "en" : "tr";

  // Konteyner sığma (önizleme)
  const upcN = parseDecimal(upc, lang);
  const cbmN = parseDecimal(cbm, lang);
  const kgN = parseDecimal(kg, lang);
  const fit = containerFit(Number.isFinite(upcN) ? upcN : null, Number.isFinite(cbmN) ? cbmN : null, Number.isFinite(kgN) ? kgN : null);
  const moqCartons = upcN && upcN > 0 && moqN && moqN > 0 ? Math.ceil(moqN / upcN) : null;

  const isNew = !initial.id;
  const status = initial.status;

  return (
    <form action={action} noValidate className="grid grid-cols-[minmax(0,1fr)] gap-x-8 gap-y-5 pb-24 lg:grid-cols-[minmax(0,1fr)_340px] lg:pb-6">
      <input type="hidden" name="lang" value={lang} />
      {initial.id && <input type="hidden" name="id" value={initial.id} />}
      <input type="hidden" name="current_status" value={status} />

      <div className="flex min-w-0 flex-col gap-5">
        {notice}
        {state.status === "error" && state.code && (
          <ErrorState title={state.code === "invalid_input" ? f.errorSummary : errorText(t.errors, state.code)} />
        )}

        {/* 1. Başlık ve açıklama — üç dil */}
        <Section title={f.sections.text}>
          <LangTabs
            label={f.langTabs}
            names={f.langNames}
            filled={titleFilled}
            required={["tr"]}
            requiredLabel={f.langRequired}
            missingLabel={f.langMissing}
            invalid={{ tr: Boolean(err.title_tr), es: Boolean(err.title_es), en: Boolean(err.title_en) }}
          >
            {(l) => (
              <div className="grid gap-3">
                <Field
                  id={`title-${l}`}
                  label={`${f.title} · ${l.toUpperCase()}`}
                  hint={l === "tr" ? f.titleHint : undefined}
                  error={msg(err[`title_${l}` as ProductField])}
                >
                  <Input
                    id={`title-${l}`}
                    name={`title_${l}`}
                    value={title[l]}
                    onChange={(e) => setTitle({ ...title, [l]: e.target.value })}
                    maxLength={160}
                    required={l === "tr"}
                    lang={l}
                    invalid={Boolean(err[`title_${l}` as ProductField])}
                  />
                </Field>
                <Field id={`desc-${l}`} label={`${f.description} · ${l.toUpperCase()}`} hint={l === "tr" ? f.descriptionHint : undefined} error={msg(err.desc)}>
                  <Textarea
                    id={`desc-${l}`}
                    name={`desc_${l}`}
                    value={desc[l]}
                    onChange={(e) => setDesc({ ...desc, [l]: e.target.value })}
                    rows={5}
                    maxLength={4000}
                    lang={l}
                  />
                </Field>
              </div>
            )}
          </LangTabs>
          {titleFilled.tr && missing.length > 0 && (
            <p className="mt-3 border-l-2 border-ink-3 pl-2 text-xs text-ink-2" data-testid="missing-translation">
              {fill(f.missingLangs, { langs: missing.map((l) => l.toUpperCase()).join(", "), fallback: fallbackLang.toUpperCase() })}
            </p>
          )}
        </Section>

        {/* 2. Kategori + GTİP */}
        <Section title={f.sections.class}>
          <div className="grid gap-3 sm:grid-cols-2">
            <Field id="category" label={f.category} error={msg(err.category)}>
              <Select id="category" name="category" value={category} onChange={(e) => setCategory(e.target.value)} invalid={Boolean(err.category)} required>
                <option value="">{f.categoryPick}</option>
                {categories.map((c) => (
                  <option key={c.id} value={c.id}>
                    {c.name}
                  </option>
                ))}
              </Select>
            </Field>
            <Field id="hs" label={f.hs} hint={f.hsHint} error={msg(err.hs_code)} optional={t.common.optional}>
              <Input
                id="hs"
                name="hs_code"
                value={hs}
                onChange={(e) => setHs(e.target.value)}
                inputMode="numeric"
                autoComplete="off"
                className="t-data"
                maxLength={16}
                invalid={Boolean(err.hs_code)}
              />
            </Field>
          </div>
          <DutyLine duty={duty} hsValid={hsValid} hasCategory={Boolean(category)} t={f.duty} levels={t.landed.confidenceLevels} lang={lang} />
        </Section>

        {/* 3. Ticari koşullar */}
        <Section title={f.sections.terms}>
          <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
            <Field id="unit" label={f.unit}>
              <Select id="unit" name="unit" value={unit} onChange={(e) => setUnit(e.target.value)}>
                {UNITS.map((u) => (
                  <option key={u} value={u}>
                    {t.units[u].other}
                  </option>
                ))}
              </Select>
            </Field>
            <Field id="moq" label={f.moq} error={msg(err.moq)}>
              <InputWithSuffix
                id="moq"
                name="moq"
                value={moq}
                onChange={(e) => {
                  const v = e.target.value;
                  // İlk kademe MOQ'yu izler (kullanıcı ayrıca değiştirmediyse)
                  setTiers((prev) => (prev.length && (prev[0].qty === moq || !prev[0].qty) ? [{ ...prev[0], qty: v }, ...prev.slice(1)] : prev));
                  setMoq(v);
                }}
                inputMode="decimal"
                suffix={us}
                invalid={Boolean(err.moq)}
                required
              />
            </Field>
            <Field id="fob_port" label={f.fobPort} error={msg(err.fob_port)}>
              <Select id="fob_port" name="fob_port" value={port} onChange={(e) => setPort(e.target.value)} invalid={Boolean(err.fob_port)}>
                {ports.map((p) => (
                  <option key={p.code} value={p.code}>
                    {p.name} · {p.code}
                  </option>
                ))}
              </Select>
            </Field>
            <Field id="lead" label={f.lead} error={msg(err.lead_time)}>
              <InputWithSuffix id="lead" name="lead_time" value={lead} onChange={(e) => setLead(e.target.value)} inputMode="numeric" suffix={f.days} invalid={Boolean(err.lead_time)} required />
            </Field>
          </div>
          <Checkbox className="mt-3" name="sample" checked={sample} onChange={(e) => setSample(e.target.checked)} label={f.sample} />
        </Section>

        {/* 4. Fiyat kademeleri */}
        <Section title={f.sections.tiers} hint={f.tiers.hint} error={msg(err.tiers)}>
          <div className="grid grid-cols-[1.5rem_minmax(0,1fr)_minmax(0,1fr)_2.5rem] items-start gap-x-2 gap-y-1">
            <span aria-hidden />
            <span className="t-narrow text-xs text-ink-3-text">{f.tiers.qty}</span>
            <span className="t-narrow text-xs text-ink-3-text">{fill(f.tiers.price, { unit: us })}</span>
            <span aria-hidden />
            {tiers.map((row, i) => {
              const issues = tierIssues(i);
              const qBad = issues.some((x) => x === "qty" || x === "order_qty" || x === "first_moq");
              const pBad = issues.some((x) => x === "price" || x === "order_price");
              const p0 = parseDecimal(tiers[0]?.price, lang);
              const pi = parseDecimal(row.price, lang);
              const off = i > 0 && p0 && pi && p0 > 0 && pi > 0 && pi < p0 ? Math.round((1 - pi / p0) * 1000) / 10 : null;
              return (
                <div key={row.key} className="contents" data-tier-row={i}>
                  <span className="t-data flex h-10 items-center text-sm text-ink-3-text">{i + 1}</span>
                  <InputWithSuffix
                    name="tier_qty"
                    aria-label={`${fill(f.tiers.row, { n: i + 1 })} · ${f.tiers.qty}`}
                    value={row.qty}
                    onChange={(e) => setTiers(tiers.map((x) => (x.key === row.key ? { ...x, qty: e.target.value } : x)))}
                    inputMode="decimal"
                    suffix={us}
                    invalid={qBad}
                  />
                  <InputWithSuffix
                    name="tier_price"
                    aria-label={`${fill(f.tiers.row, { n: i + 1 })} · ${fill(f.tiers.price, { unit: us })}`}
                    value={row.price}
                    onChange={(e) => setTiers(tiers.map((x) => (x.key === row.key ? { ...x, price: e.target.value } : x)))}
                    inputMode="decimal"
                    suffix={off ? `−${nf.dec1(off)} %` : "$"}
                    invalid={pBad}
                  />
                  <button
                    type="button"
                    onClick={() => setTiers(tiers.filter((x) => x.key !== row.key))}
                    disabled={tiers.length === 1}
                    aria-label={fill(f.tiers.remove, { n: i + 1 })}
                    title={fill(f.tiers.remove, { n: i + 1 })}
                    className="flex size-10 items-center justify-center rounded-box border border-line bg-paper text-ink-2 hover:border-signal hover:text-signal-ink disabled:opacity-30"
                  >
                    <Trash2 aria-hidden className="size-4" />
                  </button>
                  {issues.length > 0 && (
                    <p role="alert" className="col-start-2 col-end-4 -mt-0.5 mb-1 text-xs text-signal-ink">
                      {issues.map((x) => fill(f.tiers.issues[x], { moq: moqN ? qtyShort(lang, t.units, unit as keyof Dict["units"], moqN) : "—" })).join(" · ")}
                    </p>
                  )}
                </div>
              );
            })}
          </div>
          {tiers.length < MAX_TIERS && (
            <button
              type="button"
              onClick={() => setTiers([...tiers, { key: k(), qty: "", price: "" }])}
              className="mt-2 inline-flex h-9 items-center gap-1.5 rounded-box border border-line bg-paper px-3 text-sm font-semibold text-sea hover:border-sea"
            >
              <Plus aria-hidden className="size-4" />
              {f.tiers.add}
            </button>
          )}
        </Section>

        {/* 5. Paketleme + 40HC */}
        <Section title={f.sections.packing}>
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
            <Field id="upc" label={f.packing.upc} error={msg(err.upc)} optional={t.common.optional}>
              <InputWithSuffix id="upc" name="upc" value={upc} onChange={(e) => setUpc(e.target.value)} inputMode="decimal" suffix={us} invalid={Boolean(err.upc)} />
            </Field>
            <Field id="carton_cbm" label={f.packing.cbm} error={msg(err.carton_cbm)} optional={t.common.optional}>
              <InputWithSuffix id="carton_cbm" name="carton_cbm" value={cbm} onChange={(e) => setCbm(e.target.value)} inputMode="decimal" suffix="m³" invalid={Boolean(err.carton_cbm)} />
            </Field>
            <Field id="carton_kg" label={f.packing.kg} error={msg(err.carton_kg)} optional={t.common.optional}>
              <InputWithSuffix id="carton_kg" name="carton_kg" value={kg} onChange={(e) => setKg(e.target.value)} inputMode="decimal" suffix="kg" invalid={Boolean(err.carton_kg)} />
            </Field>
          </div>
          <div className="t-data mt-3 rounded-box bg-ground px-3 py-2 text-sm" data-testid="container-fit">
            {fit ? (
              <>
                <p className="font-semibold">
                  {fill(f.packing.fit, { cbm: nf.cbm(USABLE_CBM_40HC), cartons: plural(lang, fit.cartons, f.packing.cartons, { n: nf.int(fit.cartons) }) })}
                  {fit.units != null && <> · {qtyShort(lang, t.units, unit as keyof Dict["units"], fit.units)}</>}
                  {fit.kg != null && <span className="font-normal text-ink-2"> · {fill(f.packing.weight, { kg: `${nf.int(fit.kg)} kg` })}</span>}
                </p>
                {fit.weightLimited && <p className="text-xs text-ink-2">{fill(f.packing.weightLimited, { n: nf.int(fit.byVolume) })}</p>}
                {moqCartons != null && cbmN != null && (
                  <p className="text-xs text-ink-2">
                    {fill(f.packing.moqLine, {
                      cartons: plural(lang, moqCartons, f.packing.cartons, { n: nf.int(moqCartons) }),
                      cbm: nf.cbm2(moqCartons * cbmN),
                      pct: nf.pct(Math.round(((moqCartons * cbmN) / USABLE_CBM_40HC) * 1000) / 10),
                    })}
                  </p>
                )}
              </>
            ) : (
              <p className="text-ink-2">{f.packing.none}</p>
            )}
          </div>
        </Section>

        {/* 6. Özellikler */}
        <Section title={f.sections.specs} hint={f.specs.hint} error={msg(err.specs)}>
          {specs.length === 0 && <p className="text-sm text-ink-3-text">{f.specs.empty}</p>}
          <ol className="flex flex-col gap-2">
            {specs.map((s, i) => {
              const bad = Boolean(state.specs?.[i]);
              const set = (p: Partial<SpecRow>) => setSpecs(specs.map((x) => (x.key === s.key ? { ...x, ...p } : x)));
              return (
                <li key={s.key} className={cx("grid grid-cols-2 gap-2 rounded-box border p-2 sm:grid-cols-[repeat(4,minmax(0,1fr))_2.5rem] sm:border-0 sm:p-0", bad ? "border-signal" : "border-line")}>
                  {(["tr", "es", "en"] as const).map((l) => (
                    <Input
                      key={l}
                      name={`spec_k_${l}`}
                      value={s.k[l]}
                      onChange={(e) => set({ k: { ...s.k, [l]: e.target.value } })}
                      placeholder={`${f.specs.key} · ${l.toUpperCase()}`}
                      aria-label={`${fill(f.specs.keyIn, { lang: f.langNames[l] })} (${i + 1})`}
                      lang={l}
                      maxLength={80}
                      invalid={bad && l === "tr" && !s.k.tr.trim()}
                    />
                  ))}
                  <Input
                    name="spec_v"
                    value={s.v}
                    onChange={(e) => set({ v: e.target.value })}
                    placeholder={f.specs.value}
                    aria-label={`${f.specs.value} (${i + 1})`}
                    maxLength={200}
                    invalid={bad && !s.v.trim()}
                  />
                  <button
                    type="button"
                    onClick={() => setSpecs(specs.filter((x) => x.key !== s.key))}
                    aria-label={fill(f.specs.remove, { n: i + 1 })}
                    title={fill(f.specs.remove, { n: i + 1 })}
                    className="col-span-2 flex h-10 items-center justify-center rounded-box border border-line bg-paper text-ink-2 hover:border-signal hover:text-signal-ink sm:col-span-1"
                  >
                    <Trash2 aria-hidden className="size-4" />
                  </button>
                  {bad && <p className="col-span-full text-xs text-signal-ink">{f.specs.invalid}</p>}
                </li>
              );
            })}
          </ol>
          {specs.length < MAX_SPECS && (
            <button
              type="button"
              onClick={() => setSpecs([...specs, { key: k(), k: { tr: "", es: "", en: "" }, v: "" }])}
              className="mt-2 inline-flex h-9 items-center gap-1.5 rounded-box border border-line bg-paper px-3 text-sm font-semibold text-sea hover:border-sea"
            >
              <Plus aria-hidden className="size-4" />
              {f.specs.add}
            </button>
          )}
        </Section>

        {/* 7. Görseller */}
        <Section title={f.sections.images} error={msg(err.images)}>
          <ImageManager companyId={companyId} items={images} onChange={setImages} max={MAX_IMAGES} t={f.images} invalid={Boolean(err.images)} />
        </Section>
      </div>

      {/* Yan sütun: durum, eylemler, maliyet önizlemesi */}
      <aside className="flex min-w-0 flex-col gap-4 lg:sticky lg:top-[120px] lg:self-start">
        <div
          data-dock
          className={cx(
            "z-20 flex flex-col gap-2 border-line bg-paper p-3",
            "max-lg:fixed max-lg:inset-x-0 max-lg:bottom-[calc(3.5rem+env(safe-area-inset-bottom))] max-lg:border-t",
            "lg:rounded-box lg:border lg:p-4",
          )}
        >
          {busyImages && <p className="text-xs text-ink-2">{t.sellerForm.actions.waitUploads}</p>}
          <div className="flex flex-wrap gap-2 [&>*]:flex-1">
            {isNew || status === "draft" ? (
              <>
                <Button type="submit" name="intent" value="draft" variant="secondary" disabled={pending || busyImages} busy={pending}>
                  {pending ? f.actions.saving : f.actions.saveDraft}
                </Button>
                <Button type="submit" name="intent" value="publish" disabled={pending || busyImages} busy={pending}>
                  {f.actions.publish}
                </Button>
              </>
            ) : status === "paused" ? (
              <>
                <Button type="submit" name="intent" value="save" variant="secondary" disabled={pending || busyImages} busy={pending}>
                  {pending ? f.actions.saving : f.actions.save}
                </Button>
                <Button type="submit" name="intent" value="publish" disabled={pending || busyImages} busy={pending}>
                  {f.actions.resume}
                </Button>
              </>
            ) : (
              <Button type="submit" name="intent" value="save" disabled={pending || busyImages} busy={pending}>
                {pending ? f.actions.saving : f.actions.save}
              </Button>
            )}
          </div>
        </div>
        {aside && (
          <div className="flex flex-col gap-2">
            {aside}
            {dirty && <p className="text-xs text-ink-2">{f.landed.stale}</p>}
          </div>
        )}
        {!aside && isNew && <p className="rounded-box border border-line bg-paper p-4 text-sm text-ink-2">{f.landed.saveFirst}</p>}
      </aside>
    </form>
  );
}

function Section({ title, hint, error, children }: { title: string; hint?: string; error?: string; children: ReactNode }) {
  return (
    <section className="rounded-box border border-line bg-paper p-4 sm:p-5">
      <h2 className="t-head text-[15px]">{title}</h2>
      {hint && <p className="mt-0.5 text-xs text-ink-3-text">{hint}</p>}
      {error && (
        <p role="alert" className="mt-1 text-xs text-signal-ink">
          {error}
        </p>
      )}
      <div className="mt-3">{children}</div>
    </section>
  );
}

function DutyLine({
  duty,
  hsValid,
  hasCategory,
  t,
  levels,
  lang,
}: {
  duty: { d: DutyLookup | null; loading: boolean; error: boolean };
  hsValid: boolean;
  hasCategory: boolean;
  t: Dict["sellerForm"]["duty"];
  levels: Dict["landed"]["confidenceLevels"];
  lang: Lang;
}) {
  if (!hsValid && !hasCategory) return null;
  const f = fmt(lang);
  const d = duty.d;
  return (
    <div className="t-data mt-3 min-h-10 rounded-box bg-ground px-3 py-2 text-sm" aria-live="polite" data-testid="duty-line">
      {duty.loading && !d ? (
        <p className="text-ink-2">{t.loading}</p>
      ) : duty.error ? (
        <p className="text-signal-ink">{t.error}</p>
      ) : d ? (
        <>
          <p className={cx("font-semibold", duty.loading && "opacity-60")}>
            {d.basis === "hs"
              ? fill(t.hs, { pct: f.pct(d.duty_pct), prefix: d.hs_prefix ?? "" })
              : d.basis === "chapter"
                ? fill(t.chapter, { pct: f.pct(d.duty_pct), ch: d.chapter ?? "" })
                : fill(t.def, { pct: f.pct(d.duty_pct) })}
            <span className="font-normal text-ink-2">
              {d.range_low !== d.range_high && <> · {fill(t.range, { low: f.dec1(d.range_low), high: f.pct(d.range_high) })}</>}
              {" · "}
              {fill(t.confidence, { c: levels[d.confidence] })}
            </span>
          </p>
          <p className="text-xs text-ink-2">
            {!hsValid && `${t.fromCategory} `}
            {t.note}
          </p>
        </>
      ) : null}
    </div>
  );
}
