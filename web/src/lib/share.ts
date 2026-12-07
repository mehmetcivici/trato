/** WhatsApp ile paylaşım bağlantısı (BRIEF §1.8). Alıcı seçilmez; metin kişisel veri içermez (çağıran sorumlu). */
export const WA_MAX_TEXT = 1500;

export function waLink(text: string): string {
  return `https://wa.me/?text=${encodeURIComponent(text.slice(0, WA_MAX_TEXT))}`;
}
