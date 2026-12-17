"use client";

import { useEffect, useRef, useState, type KeyboardEvent } from "react";
import { ArrowLeft, ArrowRight } from "lucide-react";
import type { Feature } from "@/types";
import { FeatureExample } from "./FeatureExample";

interface FeatureRailProps {
  features: readonly Feature[];
}

const controls = [
  { label: "Previous feature", icon: ArrowLeft, direction: -1 },
  { label: "Next feature", icon: ArrowRight, direction: 1 },
] as const;

export function FeatureRail({ features }: FeatureRailProps) {
  const rail = useRef<HTMLDivElement>(null);
  const destination = useRef<number | null>(null);
  const [atStart, setAtStart] = useState(true);
  const [atEnd, setAtEnd] = useState(false);

  useEffect(() => {
    const track = rail.current!;
    const clear = () => { destination.current = null; };
    const update = () => {
      setAtStart(track.scrollLeft <= 1);
      setAtEnd(track.scrollLeft + track.clientWidth >= track.scrollWidth - 1);
      if (destination.current !== null && Math.abs(track.scrollLeft - destination.current) < 1) clear();
    };
    const observer = new ResizeObserver(() => {
      clear();
      update();
    });
    observer.observe(track);
    track.addEventListener("scroll", update);
    track.addEventListener("pointerdown", clear);
    track.addEventListener("wheel", clear, { passive: true });
    return () => {
      observer.disconnect();
      track.removeEventListener("scroll", update);
      track.removeEventListener("pointerdown", clear);
      track.removeEventListener("wheel", clear);
    };
  }, []);

  function move(direction: -1 | 1, keyboard: boolean) {
    const track = rail.current;
    if (!track || track.children.length < 2) return;
    const [first, second] = track.children;
    const step = second.getBoundingClientRect().left - first.getBoundingClientRect().left;
    // Keep repeated presses relative to the requested card, even mid-scroll.
    const index = Math.round((destination.current ?? track.scrollLeft) / step);
    const end = track.scrollWidth - track.clientWidth;
    const left = Math.min(end, Math.max(0, (index + direction) * step));
    destination.current = left;
    const instant = keyboard || window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    track.scrollTo({ left, behavior: instant ? "instant" : "smooth" });
  }

  function onKeyDown(event: KeyboardEvent<HTMLDivElement>) {
    if (event.altKey || event.metaKey || event.ctrlKey) return;
    const { key, currentTarget } = event;
    if (key === "ArrowLeft" || key === "ArrowRight") {
      move(key === "ArrowLeft" ? -1 : 1, true);
    } else if (key === "Home" || key === "End") {
      destination.current = null;
      currentTarget.scrollTo({ left: key === "Home" ? 0 : currentTarget.scrollWidth, behavior: "instant" });
    } else {
      return;
    }
    event.preventDefault();
  }

  return (
    <section id="features" className="section-wrap" aria-labelledby="features-title">
      <div className="mb-10 grid grid-cols-[1fr_auto] items-center gap-y-4 phone:mb-6 phone:gap-y-2">
        <p className="eyebrow">Features</p>
        <h2 id="features-title" className="section-heading col-start-1 row-start-2 phone:col-span-full">
          One menu bar icon.
          <span className="block text-tone">Six everyday tools.</span>
        </h2>
        <div className="col-start-2 row-start-2 flex gap-2 self-end phone:row-start-1">
          {controls.map(({ label, icon: Icon, direction }) => (
            <button
              key={label}
              type="button"
              aria-label={label}
              aria-controls="feature-cards"
              disabled={direction === -1 ? atStart : atEnd}
              onClick={(event) => move(direction, event.detail === 0)}
              className="press grid size-11 place-items-center rounded-full border border-edge bg-surface shadow-xs enabled:hover:bg-ink enabled:hover:text-paper disabled:opacity-35"
            >
              <Icon size={18} aria-hidden />
            </button>
          ))}
        </div>
      </div>
      <div
        id="feature-cards"
        ref={rail}
        role="group"
        aria-label="Capture and editing tools"
        tabIndex={0}
        onKeyDown={onKeyDown}
        className="flex snap-x snap-mandatory gap-5 overflow-x-auto overscroll-x-contain rounded-[24px] [scrollbar-width:none] [&::-webkit-scrollbar]:hidden"
      >
        {features.map(({ id, title, description }, index) => (
          <article
            key={id}
            className="min-w-0 shrink-0 basis-[calc(50%-10px)] snap-start rounded-[24px] border border-edge bg-surface p-3 single:basis-full"
          >
            <FeatureExample id={id} />
            <div className="px-3 pt-6 pb-4 phone:px-1 phone:pt-5 phone:pb-2">
              <div className="flex items-baseline justify-between gap-2">
                <h3 className="text-[25px] leading-[1.18] font-medium tracking-[-0.035em] text-balance compact:text-[22px] phone:text-[clamp(18px,5.6vw,22px)]">
                  {title}
                </h3>
                <span className="eyebrow shrink-0 tracking-normal phone:text-[10px]">
                  {String(index + 1).padStart(2, "0")} / {String(features.length).padStart(2, "0")}
                </span>
              </div>
              <p className="mt-2.5 leading-[1.55] text-pretty text-muted compact:text-[15px]">
                {description}
              </p>
            </div>
          </article>
        ))}
      </div>
    </section>
  );
}
