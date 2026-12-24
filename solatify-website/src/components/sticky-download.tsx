"use client";

import { useEffect, useState } from "react";
import { DownloadIcon } from "@/components/download-icon";
import { links } from "@/lib/content";

/** On a phone a button waits at the bottom edge while no other one is in sight. */
export function StickyDownload({ text }: { text: string }) {
  // True at first: the page opens with the button of the hero in sight.
  const [downloadInSight, setDownloadInSight] = useState(true);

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

  return (
    <div className={downloadInSight ? "mobile-sticky-cta away" : "mobile-sticky-cta"}>
      <a href={links.apk} rel="noreferrer">
        <DownloadIcon />
        {text}
      </a>
    </div>
  );
}
