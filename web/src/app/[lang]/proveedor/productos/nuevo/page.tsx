import { Suspense } from "react";
import { getDict, getLang } from "@/i18n";
import { EditorSkeleton, ProductEditorView } from "@/components/supplier/editor-view";

export async function generateMetadata() {
  return { title: getDict(await getLang()).sellerForm.newTitle };
}

export default async function NewProductPage() {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-[1200px] px-4 pt-1 lg:px-6 lg:pt-3">
      <Suspense fallback={<EditorSkeleton t={t} />}>
        <ProductEditorView lang={lang} t={t} id={null} />
      </Suspense>
    </div>
  );
}
