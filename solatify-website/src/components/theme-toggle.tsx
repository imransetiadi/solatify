"use client";

import { useEffect, useState } from "react";

type ThemeToggleProps = {
  labels: { toggle: string; light: string; dark: string };
};

export function ThemeToggle({ labels }: ThemeToggleProps) {
  const [mounted, setMounted] = useState(false);
  const [isDark, setIsDark] = useState(false);

  useEffect(() => {
    setMounted(true);
    const stored = window.localStorage.getItem("theme");
    const prefersDark = window.matchMedia("(prefers-color-scheme: dark)").matches;
    const nextDark = stored ? stored === "dark" : prefersDark;
    setIsDark(nextDark);
  }, []);

  function toggleTheme() {
    const nextDark = !isDark;
    setIsDark(nextDark);
    document.documentElement.setAttribute("data-theme", nextDark ? "dark" : "light");
    window.localStorage.setItem("theme", nextDark ? "dark" : "light");
  }

  if (!mounted) {
    return (
      <button className="theme-toggle" type="button" aria-label={labels.toggle} style={{ visibility: "hidden" }}>
        <span>☀</span> {labels.light}
      </button>
    );
  }

  return (
    <button className="theme-toggle" onClick={toggleTheme} type="button" aria-label={labels.toggle}>
      <span>{isDark ? "☾" : "☀"}</span>
      {isDark ? labels.dark : labels.light}
    </button>
  );
}
