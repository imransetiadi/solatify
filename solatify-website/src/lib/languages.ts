export type Locale = "en" | "id";

export const languages: Record<Locale, string> = {
  en: "English",
  id: "Indonesia"
};

/** Where the page stands in each language. */
export const paths: Record<Locale, string> = {
  en: "/",
  id: "/id"
};

export function isLocale(value: string | null | undefined): value is Locale {
  return value === "en" || value === "id";
}
