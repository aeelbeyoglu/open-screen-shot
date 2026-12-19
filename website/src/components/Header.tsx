"use client";

import Image from "next/image";
import { usePathname } from "next/navigation";
import {
  ArrowUpRight, BookOpen, Download, House, Info, Keyboard, Layers, Moon, PanelsTopLeft, ShieldCheck, Sun,
} from "lucide-react";
import { useEffect, useRef, useState } from "react";
import { productName, repository } from "@/data/product";

const links = [
  { id: "top", label: "Overview", icon: House },
  { id: "features", label: "Features", icon: Layers },
  { id: "workflow", label: "How it works", icon: PanelsTopLeft },
  { id: "privacy", label: "Privacy", icon: ShieldCheck },
  { id: "shortcuts", label: "Shortcuts", icon: Keyboard },
  { id: "/blog", label: "Blog", icon: BookOpen },
  { id: "/about", label: "About", icon: Info },
  { id: "install", label: "Download", icon: Download },
] as const;

function useCurrentSection(home: boolean) {
  const [current, setCurrent] = useState<string>("top");

  useEffect(() => {
    if (!home) return;
    const targets = links
      .filter(({ id }) => !id.startsWith("/"))
      .map(({ id }) => document.getElementById(id))
      .filter((el) => el !== null);
    // Read the section just below the header, with room for its heading.
    // The last section can be shorter than the available viewport.
    function update() {
      const bottom = window.scrollY + window.innerHeight >= document.documentElement.scrollHeight - 1;
      const line = Math.max(100, window.innerHeight * 0.28);
      const section = bottom ? targets.at(-1) : targets.findLast((el) => el.getBoundingClientRect().top <= line);
      setCurrent(section?.id ?? "top");
    }

    const observer = new ResizeObserver(update);
    for (const target of targets) observer.observe(target);
    window.addEventListener("scroll", update, { passive: true });
    window.addEventListener("resize", update);
    return () => {
      observer.disconnect();
      window.removeEventListener("scroll", update);
      window.removeEventListener("resize", update);
    };
  }, [home]);

  return home ? current : null;
}

function toggleTheme() {
  const root = document.documentElement;
  const theme = root.dataset.theme === "dark" ? "light" : "dark";
  root.dataset.manual = "";
  root.dataset.theme = theme;
  try {
    localStorage.setItem("theme", theme);
  } catch {
    // Keep the choice for this page when browser storage is unavailable.
  }
}

const menuLink =
  "glass-choice press flex min-h-12 items-center gap-3 rounded-[14px] px-3.5 focus-visible:-outline-offset-2";

export function Header() {
  const pathname = usePathname();
  const home = pathname === "/";
  const current = useCurrentSection(home);
  const navigation = links.map(link => {
    const { id } = link;
    const page = id.startsWith("/");
    const active = page ? pathname === id || pathname.startsWith(id + "/") : current === id;
    const ariaCurrent = active ? (pathname === id ? "page" : "location") : undefined;
    return { ...link, href: page ? id : `${home ? "" : "/"}#${id}`, ariaCurrent } as const;
  });
  const [open, setOpen] = useState(false);
  const trigger = useRef<HTMLButtonElement>(null);
  const dropdown = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!open) return;
    const compact = window.matchMedia("(width <= 980px)");
    const close = () => setOpen(false);
    function onOutside(event: Event) {
      if (!dropdown.current?.contains(event.target as Node)) close();
    }
    function onKey(event: KeyboardEvent) {
      if (event.key === "Escape") {
        close();
        trigger.current?.focus({ preventScroll: true });
      }
    }
    document.addEventListener("pointerdown", onOutside);
    document.addEventListener("focusin", onOutside);
    document.addEventListener("keydown", onKey);
    compact.addEventListener("change", close);
    return () => {
      document.removeEventListener("pointerdown", onOutside);
      document.removeEventListener("focusin", onOutside);
      document.removeEventListener("keydown", onKey);
      compact.removeEventListener("change", close);
    };
  }, [open]);

  return (
    <header className="fixed top-[22px] left-[50vw] z-20 w-[calc(100vw-48px)] max-w-[1040px] -translate-x-1/2 nav-compact:top-4 nav-compact:w-[calc(100vw-32px)]">
      <nav
        aria-label="Main"
        className="grid h-16 grid-cols-[auto_1fr_auto] items-center rounded-full pr-3 pl-4 text-sm font-medium nav-compact:h-14 nav-compact:grid-cols-[1fr_auto] nav-compact:pr-1.5 nav-compact:pl-3.5"
      >
        <div aria-hidden className="glass absolute inset-0 -z-10 rounded-full" />
        <a
          href={home ? "#top" : "/"}
          className="press flex h-11 min-w-max items-center gap-2.5 justify-self-start rounded-full text-[18px] font-[590] tracking-[-0.042em] whitespace-nowrap phone:gap-2 phone:text-[clamp(14px,4.3vw,16px)]"
        >
          <Image src="/images/icon.png" alt="" width={32} height={32} loading="eager" className="phone:size-7" />
          {productName}
        </a>
        <div className="flex items-center justify-center gap-0.5 nav-compact:hidden">
          {navigation.filter(({ id }) => id !== "top").map(({ id, label, href, ariaCurrent }) => (
            <a
              key={id}
              href={href}
              aria-current={ariaCurrent}
              className="glass-choice press flex h-11 items-center px-3 whitespace-nowrap max-[1050px]:px-2"
            >
              {label}
            </a>
          ))}
        </div>
        <div className="flex items-center justify-self-end">
          <button
            type="button"
            onClick={toggleTheme}
            className="glass-choice press grid size-11 place-items-center"
          >
            <span className="sr-only dark:hidden">Switch to dark mode</span>
            <span className="sr-only hidden dark:block">Switch to light mode</span>
            <Moon size={18} aria-hidden className="theme-icon dark:opacity-0 dark:motion-safe:rotate-45" />
            <Sun size={19} aria-hidden className="theme-icon opacity-0 motion-safe:-rotate-45 dark:opacity-100 dark:motion-safe:rotate-0" />
          </button>
          <span aria-hidden className="mx-2.5 h-[18px] w-px bg-ink/15 nav-compact:mx-0.5" />
          <a href={repository} className="glass-choice press flex h-11 items-center gap-1.5 px-3 nav-compact:hidden">
            GitHub <ArrowUpRight size={15} aria-hidden />
          </a>
          <div ref={dropdown} className="hidden nav-compact:block">
            <button
              type="button"
              ref={trigger}
              aria-expanded={open}
              aria-controls="site-links"
              aria-label={open ? "Close menu" : "Open menu"}
              onClick={() => setOpen(!open)}
              className="menu-trigger glass-choice press grid size-11 place-items-center aria-expanded:bg-fill"
            />
            <div
              id="site-links"
              inert={!open}
              aria-hidden={!open}
              className="glass nav-menu"
            >
              {navigation.map(({ id, label, href, ariaCurrent, icon: Icon }) => (
                <a
                  key={id}
                  href={href}
                  aria-current={ariaCurrent}
                  onClick={() => setOpen(false)}
                  className={menuLink}
                >
                  <Icon size={18} aria-hidden />
                  {label}
                  <span aria-hidden className={`ml-auto size-1.5 rounded-full bg-current ${ariaCurrent ? "" : "hidden"}`} />
                </a>
              ))}
              <div className="mt-1 border-t border-edge pt-1 landscape-menu:contents">
                <a href={repository} onClick={() => setOpen(false)} className={menuLink}>
                  <ArrowUpRight size={18} aria-hidden /> GitHub
                </a>
              </div>
            </div>
          </div>
        </div>
      </nav>
    </header>
  );
}
