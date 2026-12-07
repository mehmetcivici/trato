/** JSON-LD betiği. `<` kaçışlanır (XSS). Gövdede (body) kullanılır; <head> içinde değil. */
export function JsonLd({ data }: { data: Record<string, unknown> | Record<string, unknown>[] }) {
  return <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(data).replace(/</g, "\\u003c") }} />;
}
