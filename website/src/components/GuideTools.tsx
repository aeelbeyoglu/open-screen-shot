"use client";

import { Check, Link2 } from "lucide-react";
import { useEffect, useRef, useState } from "react";
import type { Section } from "@/lib/blog";

export function GuideTools({ sections, url }: { sections: Section[]; url: string }) {
  const [current, setCurrent] = useState(sections[0]?.id);
  const [copy, setCopy] = useState<"ready" | "copied" | "manual">("ready");
  const field = useRef<HTMLInputElement>(null);

  useEffect(() => {
    const headings = sections.map(({ id }) => document.getElementById(id)).filter(el => el !== null);
    function update() {
      const active = headings.findLast(el => el.getBoundingClientRect().top <= 140);
      setCurrent(active?.id ?? headings[0]?.id);
    }
    update();
    window.addEventListener("scroll", update, { passive: true });
    window.addEventListener("resize", update);
    return () => {
      window.removeEventListener("scroll", update);
      window.removeEventListener("resize", update);
    };
  }, [sections]);

  useEffect(() => {
    if (copy !== "copied") return;
    const timer = window.setTimeout(() => setCopy("ready"), 2000);
    return () => window.clearTimeout(timer);
  }, [copy]);

  async function copyLink() {
    try {
      await navigator.clipboard.writeText(url);
      setCopy("copied");
    } catch {
      setCopy("manual");
      field.current?.focus();
      field.current?.select();
    }
  }

  return (
    <>
      {sections.length > 0 && (
        <nav aria-label="On this page" className="mt-6 border-y border-edge py-5 nav-compact:mt-0 nav-compact:py-3">
          <p className="eyebrow mb-3">On this page</p>
          <div className="grid nav-compact:grid-cols-2 phone:grid-cols-1">
            {sections.map(({ id, title }) => (
              <a
                key={id} href={`#${id}`} aria-current={current === id ? "location" : undefined}
                className="border-l-2 border-edge py-2 pl-4 leading-snug text-tone hover:text-accent aria-[current=location]:border-accent aria-[current=location]:text-accent nav-compact:border-none nav-compact:py-1.5 nav-compact:pl-0"
              >
                {title}
              </a>
            ))}
          </div>
        </nav>
      )}
      <button type="button" className="glass glass-choice press mt-4 flex min-h-11 items-center gap-2 px-4 font-medium" onClick={copyLink} aria-live="polite">
        {copy === "copied" ? <Check size={16} aria-hidden /> : <Link2 size={16} aria-hidden />}
        {copy === "copied" ? "Link copied" : "Copy link"}
      </button>
      {copy === "manual" && (
        <label className="mt-2 block text-muted">
          Copy the selected link
          <input autoFocus ref={field} type="text" readOnly value={url} onFocus={event => event.target.select()} className="mt-2 block w-full rounded-md border border-edge bg-surface p-2 text-base text-ink" />
        </label>
      )}
    </>
  );
}
