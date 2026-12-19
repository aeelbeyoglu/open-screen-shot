"use client";

import Image from "next/image";
import { useEffect, useRef, useState } from "react";
import { ImageIcon, MousePointer2, Plus } from "lucide-react";
import type { Step } from "@/types";
import editorDay from "../../../docs/images/annotate-light.webp";
import editorNight from "../../../docs/images/annotate-dark.webp";
import { SelectionExample } from "./FeatureExample";

interface WalkthroughProps {
  steps: readonly Step[];
}

const canvas =
  "grid min-h-[380px] place-items-center rounded-[18px] border border-edge bg-[radial-gradient(ellipse_at_50%_75%,var(--fill)_20%,transparent_95%)] py-6 compact:min-h-[240px] phone:min-h-[200px]";

function Illustration({ id }: Pick<Step, "id">) {
  if (id === "select") {
    return (
      <div className="landscape grid aspect-video w-[85%] place-items-center overflow-hidden rounded-[10px] shadow-[0_12px_30px_#0003]">
        <SelectionExample />
      </div>
    );
  }

  if (id === "annotate") {
    return (
      <div className="w-[88%] max-w-[465px] overflow-hidden rounded-[10px] shadow-[0_12px_30px_#0003] ring-1 ring-black/10">
        <Image alt="" src={editorDay} className="h-auto w-full dark:hidden" />
        <Image alt="" src={editorNight} className="hidden h-auto w-full dark:block" />
      </div>
    );
  }

  return (
    <div className="relative w-[82%] max-w-[370px] pt-8">
        <div className="glass flex flex-col items-center gap-2 rounded-2xl p-3 pb-10">
        <div className="mb-3 flex w-full items-center gap-1.5 border-b border-edge pb-3">
          <span className="size-2 rounded-full bg-[#ff5f57]" />
          <span className="size-2 rounded-full bg-[#febc2e]" />
          <span className="size-2 rounded-full bg-[#28c840]" />
        </div>
        <div className="landscape aspect-video w-[68%] rounded-md" />
        <span className="flex items-center gap-1.5 text-xs text-muted">
          <ImageIcon size={14} /> Summit trail.png
        </span>
      </div>
      <div className="landscape absolute -top-1 right-0 aspect-[1.5] w-[40%] rotate-[8deg] rounded-lg border-2 border-white shadow-lg">
        <MousePointer2 size={28} className="absolute -bottom-3 -left-2 -rotate-[12deg] fill-black text-white drop-shadow-md" />
        <Plus size={16} className="absolute -bottom-4 left-3 rounded-full bg-[#14964d] p-0.5 text-white ring-1 ring-white" />
      </div>
    </div>
  );
}

export function Walkthrough({ steps }: WalkthroughProps) {
  const list = useRef<HTMLOListElement>(null);
  const [active, setActive] = useState<number | null>(null);
  const pinned = active !== null;

  useEffect(() => {
    if (!list.current) return;
    const rows = Array.from(list.current.children);
    const desktop = window.matchMedia(
      "(min-width: 901px) and (min-height: 600px) and (prefers-reduced-motion: no-preference)",
    );
    let observer: IntersectionObserver | undefined;

    function observe() {
      observer?.disconnect();
      if (!desktop.matches) {
        setActive(null);
        return;
      }

      setActive((current) => current ?? 0);
      // A center band as tall as the gap switches illustrations halfway between rows.
      const inset = window.innerHeight / 2 - 21;
      observer = new IntersectionObserver(
        (entries) => {
          for (const entry of entries) {
            if (entry.isIntersecting) setActive(rows.indexOf(entry.target));
          }
        },
        { rootMargin: `-${inset}px 0px` },
      );
      for (const row of rows) observer.observe(row);
    }

    observe();
    desktop.addEventListener("change", observe);
    window.addEventListener("resize", observe);
    return () => {
      observer?.disconnect();
      desktop.removeEventListener("change", observe);
      window.removeEventListener("resize", observe);
    };
  }, [steps]);

  return (
    <section id="workflow" aria-labelledby="workflow-heading" className="section-panel border border-edge bg-sub">
      <div className="section-wrap">
        <p className="eyebrow text-center">How it works</p>
        <h2 id="workflow-heading" className="section-heading mt-4 mb-12 text-center phone:mb-9">
          From screenshot to send.
        </h2>
        <div className={pinned ? "grid grid-cols-[310px_1fr] gap-12" : undefined}>
          <ol ref={list} className="grid gap-[42px]">
            {steps.map(({ id, title, description }, index) => (
              <li
                key={id}
                className={
                  pinned
                    ? "grid min-h-[380px] items-center"
                    : "grid grid-cols-[310px_1fr] items-center gap-12 compact:grid-cols-[2fr_3fr] compact:gap-5 phone:grid-cols-1"
                }
              >
                <div>
                  <span className="eyebrow text-accent">
                    {String(index + 1).padStart(2, "0")} / {String(steps.length).padStart(2, "0")}
                  </span>
                  <h3 className="mt-3 mb-3 text-[32px] leading-[1.15] font-medium tracking-[-0.04em] text-balance compact:text-[26px]">
                    {title}
                  </h3>
                  <p className="leading-[1.55] text-pretty text-muted compact:text-[15px]">{description}</p>
                </div>
                {!pinned && (
                  <div className={canvas} aria-hidden>
                    <Illustration id={id} />
                  </div>
                )}
              </li>
            ))}
          </ol>
          {pinned && (
            <div className={`${canvas} sticky top-[calc(50vh-170px)] self-start`} aria-hidden>
              {steps.map(({ id }, index) => (
                <div
                  key={id}
                  className={`col-start-1 row-start-1 grid w-full place-items-center transition-opacity duration-200 ease-[var(--ease-out)] ${index === active ? "opacity-100" : "opacity-0"}`}
                >
                  <Illustration id={id} />
                </div>
              ))}
            </div>
          )}
        </div>
      </div>
    </section>
  );
}
