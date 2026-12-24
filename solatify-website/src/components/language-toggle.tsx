"use client";

import type { MouseEvent } from "react";
import { languages, type Locale } from "@/lib/languages";

type LanguageToggleProps = {
  locale: Locale;
  label: string;
};

/** The section that is being read, so that the other language opens at the same one. */
function sectionInSight() {
  const sections = Array.from(document.querySelectorAll<HTMLElement>("section[id]"));
  return sections.filter((section) => section.getBoundingClientRect().top < window.innerHeight / 2).pop()?.id;
}

export function LanguageToggle({ locale, label }: LanguageToggleProps) {
  function keepPlace(event: MouseEvent<HTMLAnchorElement>) {
    const section = window.scrollY > 0 ? sectionInSight() : undefined;
    if (section) event.currentTarget.hash = section;
  }

  return (
    <div className="language-toggle" aria-label={label} role="group">
      {(Object.keys(languages) as Locale[]).map((code) => {
        const isActive = locale === code;

        // The address with ?lang= remembers the choice, see middleware.ts.
        return (
          <a
            aria-current={isActive ? "true" : undefined}
            aria-label={languages[code]}
            className={isActive ? "active" : undefined}
            href={`/?lang=${code}`}
            hrefLang={code}
            key={code}
            lang={code}
            onClick={keepPlace}
            title={languages[code]}
          >
            {code.toUpperCase()}
          </a>
        );
      })}
    </div>
  );
}
