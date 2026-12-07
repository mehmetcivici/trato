import { Suspense } from "react";
import { getDict, getLang, type Dict, type Lang } from "@/i18n";
import { EditorSkeleton, ProductEditorView } from "@/components/supplier/editor-view";

export async function generateMetadata() {
  return { title: getDict(await getLang()).sellerForm.editTitle };
}

export default async function EditProductPage({ params, searchParams }: PageProps<"/[lang]/proveedor/productos/[id]">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-[1200px] px-4 pt-1 lg:px-6 lg:pt-3">
      <Suspense fallback={<EditorSkeleton t={t} />}>
        <Editor lang={lang} t={t} params={params} searchParams={searchParams} />
      </Suspense>
    </div>
  );
}

async function Editor({
  lang,
  t,
  params,
  searchParams,
}: {
  lang: Lang;
  t: Dict;
  params: PageProps<"/[lang]/proveedor/productos/[id]">["params"];
  searchParams: PageProps<"/[lang]/proveedor/productos/[id]">["searchParams"];
}) {
  const [{ id }, sp] = await Promise.all([params, searchParams]);
  const one = (v: string | string[] | undefined) => (Array.isArray(v) ? v[0] : v) ?? null;
  return <ProductEditorView lang={lang} t={t} id={id} saved={one(sp.guardado)} changed={one(sp.estado)} actionError={one(sp.error)} />;
}
