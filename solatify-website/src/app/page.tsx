"use client";

import Image from "next/image";
import { useEffect, useState } from "react";
import { LanguageToggle } from "@/components/language-toggle";
import { ThemeToggle } from "@/components/theme-toggle";
import { links, localizedContent, release, type Locale } from "@/lib/content";

const screenshotSize = { width: 900, height: 2000 };

function screenshotSrc(locale: Locale, name: string) {
  return `/screenshots/${locale}/${name}.jpg`;
}

function DownloadIcon() {
  return (
    <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true" style={{ display: "block" }}>
      <path d="M12 4v11M7 10.5l5 5 5-5M5 20h14" />
    </svg>
  );
}

function DownloadButton({ store }: { store: { label: string; ready: string; soon: string } }) {
  const text = release.published ? store.ready : store.soon;
  const content = (
    <>
      <span className="store-icon">
        <DownloadIcon />
      </span>
      <span>
        <small>{store.label}</small>
        <strong>{text}</strong>
      </span>
    </>
  );

  if (!release.published) {
    return <span className="store-button store-button-disabled">{content}</span>;
  }

  return (
    <a className="store-button" href={links.apk} rel="noreferrer">
      {content}
    </a>
  );
}

export default function Home() {
  const [locale, setLocale] = useState<Locale>("en");
  // True at first: the page opens with the button of the hero in sight.
  const [downloadInSight, setDownloadInSight] = useState(true);
  const content = localizedContent[locale];

  useEffect(() => {
    const storedLocale = window.localStorage.getItem("locale");
    const firstLocale =
      storedLocale === "en" || storedLocale === "id"
        ? storedLocale
        : window.navigator.language.toLowerCase().startsWith("id")
          ? "id"
          : "en";
    setLocale(firstLocale);
    document.documentElement.lang = firstLocale;

    // Scroll reveal observer
    const observer = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add("active");
            observer.unobserve(entry.target);
          }
        });
      },
      { threshold: 0.1, rootMargin: "0px 0px -50px 0px" }
    );

    const elements = document.querySelectorAll(".reveal");
    elements.forEach((el) => observer.observe(el));

    return () => {
      elements.forEach((el) => observer.unobserve(el));
    };
  }, []);

  // On a phone a button waits at the bottom edge while no other one is in sight.
  useEffect(() => {
    const inSight = new Set<Element>();
    const observer = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) inSight.add(entry.target);
        else inSight.delete(entry.target);
      });
      setDownloadInSight(inSight.size > 0);
    });
    document.querySelectorAll("a.store-button").forEach((el) => observer.observe(el));
    return () => observer.disconnect();
  }, []);

  function changeLocale(nextLocale: Locale) {
    setLocale(nextLocale);
    document.documentElement.lang = nextLocale;
    window.localStorage.setItem("locale", nextLocale);
  }

  return (
    <main>
      <header className="site-header">
        <a className="brand" href="#top" aria-label="Solatify home">
          <span className="brand-mark image-mark">
            <Image src="/brand/solatify-logo.png" alt="" width={30} height={30} priority />
          </span>
          <span>Solatify</span>
        </a>
        <nav className="nav-links" aria-label="Primary navigation">
          <a href="#how-it-works">{content.nav.howItWorks}</a>
          <a href="#features">{content.nav.features}</a>
          <a href="#screenshots">{content.nav.preview}</a>
          <a href="#download">{content.nav.download}</a>
          <a href="#faq">{content.nav.faq}</a>
        </nav>
        <div className="header-actions">
          <LanguageToggle locale={locale} onChange={changeLocale} />
          <ThemeToggle />
        </div>
      </header>

      <section className="hero reveal" id="top">
        <div className="hero-glow" />
        <div className="hero-content">
          <div className="app-badge">
            <Image src="/brand/solatify-logo.png" alt="Solatify logo" width={42} height={42} priority />
            <span>{content.hero.badge}</span>
          </div>
          <h1>
            {content.hero.title.map((line) => (
              <span className="hero-line" key={line}>
                {line}{" "}
              </span>
            ))}
          </h1>
          <p className="hero-copy">{content.hero.copy}</p>
          <div className="store-row" aria-label={content.store.installLabel}>
            <DownloadButton store={content.store} />
            <a className="store-link" href="#screenshots">
              {content.store.preview}
            </a>
          </div>
          <div className="hero-stats" aria-label={content.hero.statsLabel}>
            {content.hero.stats.map((stat) => (
              <span key={`${stat.value}-${stat.label}`}>
                <strong>{stat.value}</strong> {stat.label}
              </span>
            ))}
          </div>
          <p className="hero-proof">{content.hero.proof}</p>
        </div>

        <div className="phone-card screenshot-hero" aria-label={content.preview.label}>
          <div className="device-pair">
            <article className="device-card">
              <div className="phone-shell real-screen-shell back-shell">
                <Image
                  src={screenshotSrc(locale, "home-light")}
                  alt={content.preview.lightAlt}
                  {...screenshotSize}
                  sizes="260px"
                  priority
                />
              </div>
            </article>
            <article className="device-card">
              <div className="phone-shell real-screen-shell front-shell">
                <Image
                  src={screenshotSrc(locale, "home-dark")}
                  alt={content.preview.darkAlt}
                  {...screenshotSize}
                  sizes="300px"
                  priority
                />
              </div>
            </article>
          </div>
          <div className="phone-preview-copy">
            <strong>{content.preview.title}</strong>
            <p>{content.preview.copy}</p>
          </div>
        </div>
      </section>

      <div className="ornament-divider" aria-hidden="true" />

      <section className="section step-section reveal" id="how-it-works">
        <div className="section-heading">
          <p className="eyebrow">{content.howItWorks.eyebrow}</p>
          <h2>{content.howItWorks.title}</h2>
          <p className="section-copy" style={{ maxWidth: "700px", margin: "12px auto 0", color: "var(--muted)" }}>
            {content.howItWorks.copy}
          </p>
        </div>
        <div className="step-grid">
          {content.howItWorks.steps.map((step) => (
            <article className="step-card" key={step.number}>
              <span>{step.number}</span>
              <h3>{step.title}</h3>
              <p>{step.description}</p>
            </article>
          ))}
        </div>
      </section>

      <div className="ornament-divider" aria-hidden="true" />

      <section className="section feature-showcase reveal" id="features">
        <div className="section-heading">
          <p className="eyebrow">{content.featuresSection.eyebrow}</p>
          <h2>{content.featuresSection.title}</h2>
        </div>
        <div className="feature-grid">
          {content.features.map((feature) => (
            <article className="feature-card" key={feature.title}>
              <span className="feature-icon">{feature.icon}</span>
              <h3>{feature.title}</h3>
              <p style={{ color: "var(--muted)", fontSize: "0.9rem", margin: "8px 0 0", lineHeight: "1.5" }}>
                {feature.description}
              </p>
            </article>
          ))}
        </div>
      </section>

      <div className="ornament-divider" aria-hidden="true" />

      <section className="section notification-section reveal">
        <div className="notification-copy">
          <p className="eyebrow">{content.notifications.eyebrow}</p>
          <h2>{content.notifications.title}</h2>
          <p>{content.notifications.copy}</p>
          <ul className="check-list">
            {content.notifications.points.map((point) => (
              <li key={point}>{point}</li>
            ))}
          </ul>
        </div>
        <div className="notification-stack" role="group" aria-label={content.notifications.examplesLabel}>
          <div className="alert-card alert-card-primary">
            <span>{content.notifications.primaryTime}</span>
            <strong style={{ color: '#fff' }}>{content.notifications.primaryTitle}</strong>
            <p>{content.notifications.primaryCopy}</p>
          </div>
          <div className="alert-card">
            <span>{content.notifications.reminderLabel}</span>
            <strong>{content.notifications.reminderTitle}</strong>
            <p>{content.notifications.reminderCopy}</p>
          </div>
        </div>
      </section>

      <div className="ornament-divider" aria-hidden="true" />

      <section className="section mosque-section reveal">
        <div>
          <p className="eyebrow">{content.mosqueSpotlight.eyebrow}</p>
          <h2>{content.mosqueSpotlight.title}</h2>
          <p style={{ margin: "12px 0 0" }}>{content.mosqueSpotlight.copy}</p>
          <ul className="check-list mosque-points">
            {content.mosqueSpotlight.points.map((point) => (
              <li key={point}>{point}</li>
            ))}
          </ul>
        </div>
        <div className="mosque-card">
          <span>{content.mosqueSpotlight.badge}</span>
          <strong>{content.mosqueSpotlight.mosqueName}</strong>
          <div className="mosque-meta">
            {content.mosqueSpotlight.rows.map(([label, value]) => (
              <div key={label}>
                <small>{label}</small>
                <b>{value}</b>
              </div>
            ))}
          </div>
        </div>
      </section>

      <div className="ornament-divider" aria-hidden="true" />

      <section className="section screenshot-section reveal" id="screenshots">
        <div className="section-heading">
          <p className="eyebrow">{content.screenshotsSection.eyebrow}</p>
          <h2>{content.screenshotsSection.title}</h2>
        </div>
        <div className="screenshot-grid">
          {content.screenshots.map((screenshot) => (
            <article className="screenshot-card" key={screenshot.name}>
              <div className="screenshot-frame">
                <Image
                  src={screenshotSrc(locale, screenshot.name)}
                  alt={screenshot.alt}
                  {...screenshotSize}
                  sizes="(max-width: 760px) 45vw, 280px"
                />
              </div>
              <strong>{screenshot.title}</strong>
            </article>
          ))}
        </div>
      </section>

      <div className="ornament-divider" aria-hidden="true" />

      <section className="section use-case-section reveal">
        <div className="section-heading">
          <p className="eyebrow">{content.useCasesSection.eyebrow}</p>
          <h2>{content.useCasesSection.title}</h2>
          <p className="section-copy" style={{ maxWidth: "700px", margin: "12px auto 0", color: "var(--muted)" }}>
            {content.useCasesSection.copy}
          </p>
        </div>
        <div className="use-case-grid">
          {content.useCases.map((useCase) => (
            <article className="use-case-card" key={useCase.title}>
              <span>{useCase.icon}</span>
              <h3>{useCase.title}</h3>
              <p>{useCase.description}</p>
            </article>
          ))}
        </div>
      </section>

      <div className="ornament-divider" aria-hidden="true" />

      <section className="section split-section reveal">
        <div>
          <p className="eyebrow">{content.why.eyebrow}</p>
          <h2>{content.why.title}</h2>
          <p className="section-copy" style={{ color: "var(--muted)", margin: "12px 0 24px" }}>
            {content.why.copy}
          </p>
          <div className="advantage-list" style={{ display: "grid", gap: "16px" }}>
            {content.advantages.map((adv) => (
              <article className="advantage-item" key={adv.title}>
                <span>{adv.title}</span>
                <p>{adv.description}</p>
              </article>
            ))}
          </div>
        </div>
        <div className="ornament-card">
          <div className="arabic" dir="rtl">
            إِنَّ الصَّلَاةَ كَانَتْ عَلَى الْمُؤْمِنِينَ كِتَابًا مَوْقُوتًا
          </div>
          <p style={{ margin: 0, fontSize: "0.9rem", color: "var(--muted)", lineHeight: "1.6" }}>
            {locale === "en"
              ? "“Indeed, prayer has been decreed upon the believers a decree of specified times.” — Surah An-Nisa: 103"
              : "“Sesungguhnya salat itu adalah kewajiban yang ditentukan waktunya atas orang-orang yang beriman.” — QS. An-Nisa: 103"}
          </p>
        </div>
      </section>

      <div className="ornament-divider" aria-hidden="true" />

      <section className="section trust-section reveal">
        <div className="section-heading">
          <p className="eyebrow">{content.trust.eyebrow}</p>
          <h2>{content.trust.title}</h2>
          <p className="section-copy" style={{ maxWidth: "700px", margin: "12px auto 0", color: "var(--muted)" }}>
            {content.trust.copy}
          </p>
        </div>
        <div className="trust-grid">
          {content.trust.items.map((item, idx) => (
            <article className="trust-card" key={item.title}>
              <span>{String(idx + 1).padStart(2, "0")}</span>
              <h3>{item.title}</h3>
              <p>{item.description}</p>
            </article>
          ))}
        </div>
      </section>

      <div className="ornament-divider" aria-hidden="true" />

      <section className="section cta-section app-download-panel reveal" id="download">
        <div>
          <p className="eyebrow">{content.cta.eyebrow}</p>
          <h2>{content.cta.title}</h2>
          <p style={{ margin: "12px 0 24px" }}>{release.published ? content.cta.ready : content.cta.soon}</p>
        </div>
        <div className="store-row centered">
          <DownloadButton store={content.store} />
        </div>
      </section>

      <div className="ornament-divider" aria-hidden="true" />

      <section className="section faq-section reveal" id="faq">
        <div className="section-heading">
          <p className="eyebrow">{content.faqSection.eyebrow}</p>
          <h2>{content.faqSection.title}</h2>
        </div>
        <div className="faq-list">
          {content.faqs.map((faq) => (
            <details key={faq.question}>
              <summary>{faq.question}</summary>
              <p>{faq.answer}</p>
            </details>
          ))}
        </div>
      </section>

      <footer className="footer">
        <span>© 2026 Solatify</span>
        <nav className="footer-links" aria-label={content.footer.label}>
          <a href={links.notes} rel="noreferrer">{content.footer.notes}</a>
          <a href={links.source} rel="noreferrer">{content.footer.source}</a>
        </nav>
      </footer>

      {release.published && (
        <div className={downloadInSight ? "mobile-sticky-cta away" : "mobile-sticky-cta"}>
          <a href={links.apk} rel="noreferrer">
            <DownloadIcon />
            {content.store.ready}
          </a>
        </div>
      )}
    </main>
  );
}
