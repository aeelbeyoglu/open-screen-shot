"use client";

import { useLayoutEffect, useRef } from "react";
import { Check, Copy, MousePointer2, Pencil } from "lucide-react";
import { animateCapture } from "@/lib/captureTour";
import { AnnotationTools } from "./AnnotationTools";

export function CaptureTour({ paused }: { paused: boolean }) {
  const stage = useRef<HTMLDivElement>(null);
  const syncPlayback = useRef<() => void>(() => {});

  useLayoutEffect(() => {
    const node = stage.current!;
    const hero = node.closest("section")!;
    let animations: Animation[] = [];
    let visible = false;

    const sync = () => {
      const play = visible && !document.hidden && node.dataset.paused !== "true";
      for (const animation of animations) {
        if (play) animation.play();
        else animation.pause();
      }
    };
    syncPlayback.current = sync;

    // Keep the same moment in the story when the frame or wallpaper changes size.
    const resize = new ResizeObserver(() => {
      const time = animations[0]?.currentTime ?? 0;
      for (const animation of animations) animation.cancel();
      animations = animateCapture(node, hero);
      for (const animation of animations) animation.currentTime = time;
      sync();
    });
    const viewport = new IntersectionObserver(([entry]) => {
      visible = entry.isIntersecting;
      sync();
    });

    resize.observe(hero);
    resize.observe(node);
    viewport.observe(node);
    document.addEventListener("visibilitychange", sync);
    return () => {
      document.removeEventListener("visibilitychange", sync);
      viewport.disconnect();
      resize.disconnect();
      for (const animation of animations) animation.cancel();
    };
  }, []);

  useLayoutEffect(() => syncPlayback.current(), [paused]);

  return (
    <div
      ref={stage}
      aria-hidden
      data-paused={paused}
      className="pointer-events-none absolute inset-0 select-none"
    >
      <div data-frame className="invisible absolute">
        <div data-selection className="absolute inset-0 drop-shadow-[0_1px_2px_#0005]">
          <div data-reveal className="absolute inset-0 overflow-hidden border-t border-l border-white bg-white/5">
            <div data-edge className="absolute inset-0 border-r border-b border-white" />
          </div>
          <div className="absolute -top-1 -left-1 size-2 rounded-full bg-white" />
          <div data-ne className="absolute -top-1 -right-1 size-2 rounded-full bg-white" />
          <div data-sw className="absolute -bottom-1 -left-1 size-2 rounded-full bg-white" />
          <div data-size className="glass-hud absolute right-3 bottom-3 rounded-full px-2.5 py-1 text-[11px] font-medium tracking-normal tabular-nums" />
        </div>

        <div data-shot className="absolute inset-0 overflow-hidden rounded-[14px] shadow-[0_18px_44px_-4px_#070e2780,0_3px_10px_#0004] ring-2 ring-white/85 dark:ring-white/40">
          <div data-wallpaper className="hero-sky absolute isolate" />
          <div data-flash className="absolute inset-0 bg-white" />
          <div data-editor className="@container absolute inset-x-0 top-0 flex h-11 items-center justify-between px-1.5">
            <AnnotationTools />
            <span data-copy className="glass-action flex h-[30px] w-[68px] items-center justify-center gap-1.5 text-xs font-medium">
              <Copy size={13} /> Copy
            </span>
          </div>
          <svg data-ink className="absolute inset-0 size-full stroke-annotation drop-shadow-[0_1px_2px_#30130077]" fill="none" strokeLinecap="round" strokeLinejoin="round">
            <path data-line />
            <path data-head />
          </svg>
        </div>

        <div data-shortcut className="glass absolute top-1/2 left-1/2 flex -translate-1/2 items-center gap-1.5 rounded-[18px] px-3 py-2.5 text-sm font-medium whitespace-nowrap">
          <span className="mr-1">Capture area</span>
          <kbd data-keys className="flex gap-1.5 font-sans">
            {["⌃", "⇧", "4"].map((key) => (
              <span key={key} className="grid size-6 place-items-center rounded-md border border-edge bg-surface shadow-[0_2px_var(--edge)]">{key}</span>
            ))}
          </kbd>
        </div>
        <div data-annotate className="glass-hud absolute flex -translate-1/2 items-center gap-1.5 rounded-full px-3 py-1.5 text-xs font-medium">
          <Pencil size={13} /> Annotate
        </div>
        <div data-copied className="glass absolute left-1/2 flex -translate-x-1/2 items-center gap-2 rounded-full px-3 py-2 text-sm font-medium whitespace-nowrap">
          <span className="glass-selected grid size-5 place-items-center rounded-full">
            <Check size={14} strokeWidth={3} />
          </span>
          Copied to clipboard
        </div>

        <div data-pointer className="absolute top-0 left-0">
          <svg data-crosshair className="absolute -top-[15px] -left-[15px] size-[30px] drop-shadow-sm" viewBox="0 0 30 30">
            <path stroke="white" strokeWidth="3" d="M15 0v30 M0 15h30" />
            <path stroke="black" strokeWidth="1.6" d="M15 0v30 M0 15h30" />
          </svg>
          <span data-click className="absolute -top-4 -left-4 size-8 rounded-full border-2 border-white bg-white/25" />
          <MousePointer2 data-mouse size={26} className="absolute -top-[4px] -left-[5px] fill-black text-white drop-shadow-[0_2px_2px_#0006]" />
        </div>
      </div>
    </div>
  );
}
