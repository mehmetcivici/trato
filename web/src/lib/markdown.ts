/**
 * Küçük, bağımlılıksız Markdown ayrıştırıcı — yalnız content/ içindeki biçimi bilir:
 * ön bilgi (YAML: title, description, slug), H1/H2/H3, paragraf, madde/numaralı liste (tek satırlık),
 * tablo (hizalama işaretli), **kalın**, [bağlantı](adres), `\*` kaçışı. Başka bir şey desteklenmez.
 */
export type Inline = { t: "text"; v: string } | { t: "strong"; c: Inline[] } | { t: "link"; href: string; c: Inline[] };

export type Block =
  | { t: "h2" | "h3"; id: string; c: Inline[]; plain: string }
  | { t: "p"; c: Inline[] }
  | { t: "ul" | "ol"; items: Inline[][] }
  | { t: "table"; head: Inline[][]; align: ("l" | "r" | "c")[]; rows: Inline[][][] };

export type Doc = {
  meta: { title: string; description: string; slug: string };
  /** İlk H1 (sayfa başlığı). */
  h1: string;
  blocks: Block[];
};

export function slugify(s: string): string {
  return s
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "")
    .toLowerCase()
    .replace(/ı/g, "i")
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 60);
}

export function inline(src: string): Inline[] {
  const out: Inline[] = [];
  const re = /\*\*(.+?)\*\*|\[([^\]]+)\]\(([^)\s]+)\)/;
  let rest = src;
  while (rest) {
    const m = re.exec(rest);
    if (!m) break;
    if (m.index > 0) out.push({ t: "text", v: unescape(rest.slice(0, m.index)) });
    if (m[1] !== undefined) out.push({ t: "strong", c: inline(m[1]) });
    else out.push({ t: "link", href: m[3], c: inline(m[2]) });
    rest = rest.slice(m.index + m[0].length);
  }
  if (rest) out.push({ t: "text", v: unescape(rest) });
  return out;
}

const unescape = (s: string) => s.replace(/\\([\\*_`[\]()#|])/g, "$1");

/** Satır içi düğümleri düz metne çevirir (içindekiler, FAQ JSON-LD). */
export function plainText(nodes: Inline[]): string {
  return nodes.map((n) => (n.t === "text" ? n.v : plainText(n.c))).join("");
}

function splitRow(line: string): string[] {
  const cells: string[] = [];
  let cur = "";
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (ch === "\\" && line[i + 1] === "|") {
      cur += "|";
      i++;
    } else if (ch === "|") {
      cells.push(cur);
      cur = "";
    } else cur += ch;
  }
  cells.push(cur);
  if (cells[0].trim() === "") cells.shift();
  if (cells.length && cells[cells.length - 1].trim() === "") cells.pop();
  return cells.map((c) => c.trim());
}

export function parseMarkdown(raw: string, vars: Record<string, string> = {}): Doc {
  let src = raw.replace(/\r\n?/g, "\n").replace(/\{\{(\w+)\}\}/g, (m, k: string) => (k in vars ? vars[k] : m));
  const meta: Record<string, string> = {};
  const fm = /^---\n([\s\S]*?)\n---\n?/.exec(src);
  if (fm) {
    for (const line of fm[1].split("\n")) {
      const kv = /^(\w+):\s*(.*)$/.exec(line);
      if (kv) meta[kv[1]] = kv[2].trim().replace(/^"(.*)"$/, "$1").replace(/\\"/g, '"');
    }
    src = src.slice(fm[0].length);
  }
  const lines = src.split("\n");
  const blocks: Block[] = [];
  const seen = new Map<string, number>();
  let h1 = "";
  let i = 0;
  while (i < lines.length) {
    const line = lines[i];
    if (!line.trim()) {
      i++;
      continue;
    }
    const h = /^(#{1,3})\s+(.*)$/.exec(line);
    if (h) {
      const text = h[2].trim();
      if (h[1] === "#") {
        if (!h1) h1 = plainText(inline(text));
      } else {
        const c = inline(text);
        const plain = plainText(c);
        let id = slugify(plain) || "s";
        const n = seen.get(id) ?? 0;
        seen.set(id, n + 1);
        if (n) id = `${id}-${n + 1}`;
        blocks.push({ t: h[1] === "##" ? "h2" : "h3", id, c, plain });
      }
      i++;
      continue;
    }
    if (line.trimStart().startsWith("|") && /^\s*\|[\s:|-]+\|\s*$/.test(lines[i + 1] ?? "")) {
      const head = splitRow(line).map(inline);
      const align = splitRow(lines[i + 1]).map((c) => (/^:-+:$/.test(c) ? "c" : /-:$/.test(c) ? "r" : "l")) as ("l" | "r" | "c")[];
      i += 2;
      const rows: Inline[][][] = [];
      while (i < lines.length && lines[i].trimStart().startsWith("|")) {
        rows.push(splitRow(lines[i]).map(inline));
        i++;
      }
      blocks.push({ t: "table", head, align, rows });
      continue;
    }
    const li = /^(\d+\.|[-*])\s+(.*)$/.exec(line);
    if (li) {
      const ordered = /^\d/.test(li[1]);
      const items: Inline[][] = [];
      while (i < lines.length) {
        const m = /^(\d+\.|[-*])\s+(.*)$/.exec(lines[i]);
        if (!m || /^\d/.test(m[1]) !== ordered) break;
        items.push(inline(m[2]));
        i++;
      }
      blocks.push({ t: ordered ? "ol" : "ul", items });
      continue;
    }
    // paragraf: boş satıra ya da başka bir blok başlangıcına kadar
    const buf = [line.trim()];
    i++;
    while (i < lines.length && lines[i].trim() && !/^(#{1,3}\s|\d+\.\s|[-*]\s|\|)/.test(lines[i])) {
      buf.push(lines[i].trim());
      i++;
    }
    blocks.push({ t: "p", c: inline(buf.join(" ")) });
  }
  return { meta: { title: meta.title ?? h1, description: meta.description ?? "", slug: meta.slug ?? "" }, h1, blocks };
}
