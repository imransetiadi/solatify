import { NextResponse, type NextRequest } from "next/server";
import { isLocale, paths, type Locale } from "@/lib/languages";

const cookie = "locale";

function openIn(request: NextRequest, locale: Locale) {
  return NextResponse.redirect(new URL(paths[locale], request.url));
}

/**
 * Only for the address without a language: `/?lang=id` remembers the choice made on the page, and
 * whoever made none is sent on to /id when their browser speaks Indonesian. Search engines send no
 * language and find both pages at their own address.
 */
export function middleware(request: NextRequest) {
  const chosen = request.nextUrl.searchParams.get("lang");
  if (isLocale(chosen)) {
    const response = openIn(request, chosen);
    response.cookies.set(cookie, chosen, { maxAge: 365 * 24 * 60 * 60, sameSite: "lax" });
    return response;
  }

  const remembered = request.cookies.get(cookie)?.value;
  // "in" is what old Android phones call Indonesian.
  const speaksIndonesian = /^\s*i[dn]\b/i.test(request.headers.get("accept-language") ?? "");
  const locale = isLocale(remembered) ? remembered : speaksIndonesian ? "id" : "en";
  return locale === "id" ? openIn(request, locale) : NextResponse.next();
}

export const config = { matcher: "/" };
