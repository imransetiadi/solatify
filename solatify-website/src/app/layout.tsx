import type { Metadata, Viewport } from "next";
import "./globals.css";

export const metadata: Metadata = {
  metadataBase: new URL("https://solatify.my.id"),
  title: "Solatify: prayer times, adhan, and Qur’an | Jadwal salat, adzan, dan Al Qur’an",
  description:
    "Prayer times, the adhan, the whole Qur’an offline, the qibla, and a prayer tracker for Android. In Indonesian and English, free, with no account and no ads. Jadwal salat, adzan, Al Qur’an tanpa internet, arah kiblat, dan tracker salat.",
  keywords: [
    "Solatify",
    "prayer times",
    "adhan app",
    "offline quran",
    "quran recitation",
    "qibla",
    "dhikr",
    "hijri calendar",
    "jadwal salat",
    "jadwal sholat Kemenag",
    "aplikasi adzan",
    "Al Quran offline",
    "arah kiblat",
    "masjid terdekat",
    "tracker salat"
  ],
  applicationName: "Solatify",
  manifest: "/manifest.webmanifest",
  icons: {
    icon: "/icon.png",
    apple: "/apple-icon.png"
  },
  openGraph: {
    title: "Solatify: your daily prayer companion",
    description:
      "Prayer times, the adhan, the whole Qur’an offline, the qibla, and a prayer tracker for Android. Free, with no account and no ads.",
    type: "website",
    url: "https://solatify.my.id",
    siteName: "Solatify",
    images: [
      {
        url: "/icon.png",
        width: 512,
        height: 512,
        alt: "Solatify app icon"
      }
    ]
  },
  twitter: {
    card: "summary",
    title: "Solatify: your daily prayer companion",
    description:
      "Prayer times, the adhan, the whole Qur’an offline, the qibla, and a prayer tracker for Android. Free, with no account and no ads.",
    images: ["/icon.png"]
  }
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#fff7ed" },
    { media: "(prefers-color-scheme: dark)", color: "#160f0a" }
  ]
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en" data-theme="light" suppressHydrationWarning>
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
                  
                  const storedLocale = localStorage.getItem('locale');
                  if (storedLocale === 'en' || storedLocale === 'id') {
                    document.documentElement.setAttribute('lang', storedLocale);
                  }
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
