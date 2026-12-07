/**
 * Tarayıcıda görsel küçültme (BRIEF §2.2): yüklemeden önce iki boyut, JPEG.
 *   tam boy ≤1280 px, hedef ≤180 KB · küçük (-thumb) ≤360 px, hedef ≤25 KB
 * Kalite 0,82'den 0,4'e kademeli iner; yetmezse kenar %85'e küçülür (seed yükleyicisiyle aynı yaklaşım).
 * Yalnız istemci (canvas / createImageBitmap).
 */

export interface Resized {
  blob: Blob;
  width: number;
  height: number;
}

export const FULL = { max: 1280, bytes: 180 * 1024 };
export const THUMB = { max: 360, bytes: 25 * 1024 };

async function decode(file: Blob): Promise<ImageBitmap | HTMLImageElement> {
  if (typeof createImageBitmap === "function") {
    try {
      return await createImageBitmap(file, { imageOrientation: "from-image" });
    } catch {
      // bazı biçimlerde (eski Safari) <img> yedeği
    }
  }
  const url = URL.createObjectURL(file);
  try {
    const img = new Image();
    img.decoding = "async";
    img.src = url;
    await img.decode();
    return img;
  } finally {
    URL.revokeObjectURL(url);
  }
}

const toBlob = (canvas: HTMLCanvasElement, q: number) =>
  new Promise<Blob>((resolve, reject) =>
    canvas.toBlob((b) => (b ? resolve(b) : reject(new Error("encode"))), "image/jpeg", q),
  );

async function encode(src: CanvasImageSource, sw: number, sh: number, target: { max: number; bytes: number }): Promise<Resized> {
  let scale = Math.min(1, target.max / Math.max(sw, sh));
  for (let attempt = 0; attempt < 6; attempt++) {
    const w = Math.max(1, Math.round(sw * scale));
    const h = Math.max(1, Math.round(sh * scale));
    const canvas = document.createElement("canvas");
    canvas.width = w;
    canvas.height = h;
    const ctx = canvas.getContext("2d");
    if (!ctx) throw new Error("canvas");
    // JPEG saydamlık taşımaz: PNG saydam alanlar beyaz olsun (siyah değil)
    ctx.fillStyle = "#fff";
    ctx.fillRect(0, 0, w, h);
    ctx.imageSmoothingQuality = "high";
    ctx.drawImage(src, 0, 0, w, h);
    let last: Blob | null = null;
    for (const q of [0.82, 0.74, 0.66, 0.58, 0.5, 0.42]) {
      last = await toBlob(canvas, q);
      if (last.size <= target.bytes) return { blob: last, width: w, height: h };
    }
    scale *= 0.85;
    if (attempt === 5 && last) return { blob: last, width: w, height: h };
  }
  throw new Error("encode");
}

/** Dosyayı iki boyuta küçültür. Desteklenmeyen/bozuk dosyada hata fırlatır. */
export async function resizeForUpload(file: Blob): Promise<{ full: Resized; thumb: Resized }> {
  const bmp = await decode(file);
  const sw = "naturalWidth" in bmp ? bmp.naturalWidth : bmp.width;
  const sh = "naturalHeight" in bmp ? bmp.naturalHeight : bmp.height;
  if (!sw || !sh) throw new Error("decode");
  const full = await encode(bmp, sw, sh, FULL);
  const thumb = await encode(bmp, sw, sh, THUMB);
  if ("close" in bmp) bmp.close();
  return { full, thumb };
}

/** Logo/kapak: tek boyut, JPEG (saydam alanlar beyaz). */
export async function resizeSingle(file: Blob, max: number, bytes: number): Promise<Resized> {
  const bmp = await decode(file);
  const sw = "naturalWidth" in bmp ? bmp.naturalWidth : bmp.width;
  const sh = "naturalHeight" in bmp ? bmp.naturalHeight : bmp.height;
  if (!sw || !sh) throw new Error("decode");
  const out = await encode(bmp, sw, sh, { max, bytes });
  if ("close" in bmp) bmp.close();
  return out;
}
