import { NextResponse, type NextRequest } from "next/server";
import { updateSession } from "@/lib/supabase/proxy-session";
import { preferredLang, safeNext } from "@/lib/lang-pref";

const LANGS = ["es", "tr", "en"] as const;
const LANG_COOKIE = "trato_lang";
/** Kayıt tamamlanmış kullanıcının kimliği; her istekte my_context çağırmamak için. */
const ONB_COOKIE = "trato_onb";

/** Oturum gerektiren yollar (dil önekinden sonra). */
const PROTECTED = /^\/(mensajes|pedidos|cuenta|notificaciones|solicitudes\/nueva|registro\/completar|proveedor)(\/|$)/;
/** Yönetim: admin dışındaki herkese (oturumsuz dahil) 404 — varlığı gizlenir. */
const ADMIN = /^\/admin(\/|$)/;
const AUTH_PAGES = /^\/(ingresar|registro)\/?$/;
const ONBOARDING = /^\/registro\/completar\/?$/;

/** Accept-Language'dan desteklenen ilk dil; yoksa es (saf mantık: lib/lang-pref.ts, birim testli). */
function preferred(req: NextRequest): string {
  return preferredLang(req.cookies.get(LANG_COOKIE)?.value, req.headers.get("accept-language"));
}

/**
 * 1) Dil öneki olmayan adresleri tercih edilen dile yönlendirir.
 * 2) Supabase oturumunu yeniler (çerezler).
 * 3) Korunan sayfalarda oturum yoksa girişe (dönüş adresiyle), kaydı tamamlanmamışsa kayıt tamamlamaya yollar.
 */
export async function proxy(req: NextRequest) {
  const { pathname, search } = req.nextUrl;
  const first = pathname.split("/")[1];
  if (!(LANGS as readonly string[]).includes(first)) {
    const url = req.nextUrl.clone();
    url.pathname = `/${preferred(req)}${pathname === "/" ? "" : pathname}`;
    return NextResponse.redirect(url);
  }
  const lang = first;
  const rest = pathname.slice(lang.length + 1) || "/";

  const s = await updateSession(req);
  const redirect = (to: string, extra?: (r: NextResponse) => void) => {
    const r = NextResponse.redirect(new URL(to, req.url));
    for (const c of s.response().cookies.getAll()) r.cookies.set(c);
    extra?.(r);
    return r;
  };

  if (ADMIN.test(rest)) {
    let isAdmin = false;
    if (s.userId) {
      const { data } = await s.supabase.rpc("my_context");
      isAdmin = (data as { profile?: { role?: string } | null } | null)?.profile?.role === "admin";
    }
    if (!isAdmin) {
      const r = NextResponse.rewrite(new URL(`/${lang}/404`, req.url));
      for (const c of s.response().cookies.getAll()) r.cookies.set(c);
      return r;
    }
  }

  if (!s.userId) {
    if (PROTECTED.test(rest)) return redirect(`/${lang}/ingresar?next=${encodeURIComponent(pathname + search)}`);
    const res = s.response();
    if (req.cookies.get(ONB_COOKIE)) res.cookies.delete(ONB_COOKIE);
    return res;
  }

  if (AUTH_PAGES.test(rest)) return redirect(safeNext(req.nextUrl.searchParams.get("next"), lang));

  let onboarded = req.cookies.get(ONB_COOKIE)?.value === s.userId;
  if (!onboarded) {
    const { data } = await s.supabase.rpc("my_context");
    onboarded = Boolean((data as { profile?: unknown } | null)?.profile);
    if (!onboarded && !ONBOARDING.test(rest)) {
      return redirect(`/${lang}/registro/completar?next=${encodeURIComponent(pathname + search)}`);
    }
    if (onboarded) {
      const set = (r: NextResponse) =>
        r.cookies.set(ONB_COOKIE, s.userId!, { path: "/", httpOnly: true, sameSite: "lax", maxAge: 60 * 60 * 24 * 30 });
      if (ONBOARDING.test(rest)) return redirect(safeNext(req.nextUrl.searchParams.get("next"), lang), set);
      const res = s.response();
      set(res);
      return res;
    }
  } else if (ONBOARDING.test(rest)) {
    return redirect(safeNext(req.nextUrl.searchParams.get("next"), lang));
  }
  return s.response();
}

export const config = {
  // _next, api, design galerisi ve uzantılı dosyalar (manifest, simge, görsel) hariç
  matcher: ["/((?!_next|api|design|fixtures|brand|icons|.*\\..*).*)"],
};
