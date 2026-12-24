import type { Metadata, Viewport } from "next";
import "./globals.css";
import { localizedContent } from "@/lib/content";
import { paths, type Locale } from "@/lib/languages";

/** Title, sharing tags, and the address of the other language, for the page in [locale]. */
export function metadataFor(locale: Locale): Metadata {
  const { title, description, shareTitle } = localizedContent[locale].meta;
  const image = {
    url: `/share/${locale}.jpg`,
    width: 1200,
    height: 630,
    alt: `Solatify. ${localizedContent[locale].hero.title.join(" ")}`
  };

  return {
    metadataBase: new URL("https://solatify.my.id"),
    title,
    description,
    applicationName: "Solatify",
    manifest: "/manifest.webmanifest",
    alternates: {
      canonical: paths[locale],
      languages: { ...paths, "x-default": paths.en }
    },
    icons: {
      icon: "/icon.png",
      apple: "/apple-icon.png"
    },
    openGraph: {
      title: shareTitle,
      description,
      type: "website",
      url: paths[locale],
      siteName: "Solatify",
      locale: locale === "id" ? "id_ID" : "en_US",
      alternateLocale: locale === "id" ? "en_US" : "id_ID",
      images: [image]
    },
    twitter: {
      card: "summary_large_image",
      title: shareTitle,
      description,
      images: [image]
    }
  };
}

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#fff7ed" },
    { media: "(prefers-color-scheme: dark)", color: "#160f0a" }
  ]
};

/** Each language has a root layout of its own, so that the server already sends the right `lang`. */
export function RootDocument({ locale, children }: Readonly<{ locale: Locale; children: React.ReactNode }>) {
  return (
    <html lang={locale} data-theme="light" suppressHydrationWarning>
      <head>
        <script
          dangerouslySetInnerHTML={{
            __html: `
              (function() {
                try {
                  const storedTheme = localStorage.getItem('theme');
                  const prefersDark = window.matchMedia('(prefers-color-scheme: dark)').matches;
                  const theme = storedTheme || (prefersDark ? 'dark' : 'light');
                  document.documentElement.setAttribute('data-theme', theme);
                } catch (e) {}
              })();
            `
          }}
        />
        <noscript>
          <style>{`.reveal { opacity: 1 !important; transform: none !important; animation: none !important; }`}</style>
        </noscript>
      </head>
      <body>{children}</body>
    </html>
  );
}
