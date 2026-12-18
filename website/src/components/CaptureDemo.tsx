"use client";

import { useEffect, useRef, useState, type KeyboardEvent } from "react";
import {
  AppWindowMac, Check, CirclePause, CirclePlay, Copy, Monitor, Pause, Play, ScanText,
  SquareDashedMousePointer, Video, type LucideIcon,
} from "lucide-react";
import type { CaptureMode } from "@/types";
import { AreaDemo } from "./AreaDemo";
import { CaptureTour } from "./CaptureTour";

const tools = [
  { name: "Area", icon: SquareDashedMousePointer },
  { name: "Window", icon: AppWindowMac },
  { name: "Fullscreen", icon: Monitor },
  { name: "Text", icon: ScanText },
  { name: "Record", icon: Video },
] as const satisfies readonly { name: CaptureMode; icon: LucideIcon }[];

const sample = "Summit trail\n2,486 meters";

function TextDemo() {
  const field = useRef<HTMLTextAreaElement>(null);
  const [result, setResult] = useState("Copy text");
  const reset = useRef<number | undefined>(undefined);

  useEffect(() => () => window.clearTimeout(reset.current), []);

  async function copy() {
    window.clearTimeout(reset.current);
    try {
      await navigator.clipboard.writeText(sample);
      if (!field.current) return;
      setResult("Copied");
    } catch {
      if (!field.current) return;
      field.current.focus({ preventScroll: true });
      field.current.select();
      setResult("Selected. Copy manually");
    }
    reset.current = window.setTimeout(() => setResult("Copy text"), 4000);
  }

  return (
    <div className="w-[254px] rounded-2xl border border-white/25 bg-paper/95 p-3.5 text-left shadow-xl backdrop-blur-md">
      <textarea
        ref={field}
        aria-label="Recognized sample text"
        className="mb-3 block w-full resize-none bg-transparent px-1 text-base leading-[22px] select-all"
        readOnly
        rows={2}
        value={sample}
      />
      <button
        type="button"
        className="press flex h-11 w-full items-center justify-center gap-2 rounded-[10px] bg-ink text-sm font-medium text-paper hover:bg-ink/90"
        onClick={copy}
        aria-live="polite"
      >
        {result === "Copied" ? <Check size={16} /> : <Copy size={16} />}
        {result}
      </button>
    </div>
  );
}

function RecordingDemo() {
  const [paused, setPaused] = useState(false);
  const [seconds, setSeconds] = useState(0);

  useEffect(() => {
    if (paused) return;
    let id: number | undefined;
    const sync = () => {
      window.clearInterval(id);
      if (!document.hidden) id = window.setInterval(() => setSeconds((time) => time + 1), 1000);
    };
    sync();
    document.addEventListener("visibilitychange", sync);
    return () => {
      window.clearInterval(id);
      document.removeEventListener("visibilitychange", sync);
    };
  }, [paused]);

  return (
    <div className="selection-frame grid h-[86%] max-h-[252px] w-[74%] max-w-[504px] place-items-center">
      <div className="flex items-center gap-3 rounded-full border border-white/20 bg-black/70 py-1 pr-1 pl-4 text-sm text-white shadow-md backdrop-blur-md">
        <span className={`size-2.5 rounded-full ${paused ? "bg-white" : "bg-red-500"}`} />
        Demo
        <span className="tabular-nums">
          {String(Math.floor(seconds / 60)).padStart(2, "0")}:{String(seconds % 60).padStart(2, "0")}
        </span>
        <button
          type="button"
          onClick={() => setPaused(!paused)}
          className="press grid size-11 place-items-center rounded-full bg-white/15 hover:bg-white/25"
          aria-label={paused ? "Resume demo" : "Pause demo"}
        >
          {paused ? <Play size={16} /> : <Pause size={16} />}
        </button>
      </div>
    </div>
  );
}

function Example({ mode }: { mode: Exclude<CaptureMode, "Area"> }) {
  switch (mode) {
    case "Window":
      return (
        <div className="landscape h-[90%] max-h-[252px] w-[74%] max-w-[430px] overflow-hidden rounded-[14px] border border-white/60 shadow-2xl ring-4 ring-sky-300/60">
          <div className="relative flex h-[34px] items-center gap-1.5 bg-paper/95 pl-3">
            <span className="size-2.5 rounded-full bg-[#ff5f57]" />
            <span className="size-2.5 rounded-full bg-[#febc2e]" />
            <span className="size-2.5 rounded-full bg-[#28c840]" />
            <span className="absolute inset-x-0 text-xs font-medium">Summit trail</span>
          </div>
        </div>
      );
    case "Fullscreen":
      return (
        <div className="relative mb-4 flex aspect-video h-[72%] max-h-[222px] max-w-[80%] justify-center rounded-xl border-[7px] border-[#191919] shadow-2xl ring-1 ring-white/40">
          <div className="landscape w-full rounded" />
          <div className="absolute -bottom-6 h-[18px] w-[17%] border-b-[3px] border-[#aab0b6] bg-linear-to-b from-[#818688] to-[#e6ebed]" />
        </div>
      );
    case "Text":
      return <TextDemo />;
    case "Record":
      return <RecordingDemo />;
  }
}

const toolStyle =
  "flex h-[54px] flex-col items-center justify-center gap-1.5 text-[12px] leading-none font-medium tracking-[-0.01em] phone:h-[50px] phone:text-[11px]";

function ToolLabel({ name, icon: Icon }: (typeof tools)[number]) {
  return (
    <>
      <Icon size={19} aria-hidden />
      {name === "Fullscreen" ? "Screen" : name}
    </>
  );
}

export function CaptureDemo() {
  const [index, setIndex] = useState(0);
  const [tour, setTour] = useState<"playing" | "paused" | "manual">("manual");
  const mode = tools[index].name;

  useEffect(() => {
    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)");
    if (!reduced.matches) setTour("playing");
    const stop = () => setTour("manual");
    reduced.addEventListener("change", stop);
    return () => reduced.removeEventListener("change", stop);
  }, []);

  function selectTool(i: number) {
    setTour("manual");
    setIndex(i);
  }

  function toggleTour() {
    setIndex(0);
    setTour(tour === "playing" ? "paused" : "playing");
  }

  function onKeyDown(event: KeyboardEvent<HTMLDivElement>) {
    const count = tools.length;
    const next = {
      ArrowRight: (index + 1) % count,
      ArrowLeft: (index + count - 1) % count,
      Home: 0,
      End: count - 1,
    }[event.key];

    if (next === undefined || event.altKey || event.metaKey || event.ctrlKey) return;
    event.preventDefault();
    selectTool(next);
    event.currentTarget.querySelectorAll("button")[next].focus({ preventScroll: true });
  }

  return (
    <div
      role="group"
      aria-label="Capture demo using a sample landscape"
      className="flex flex-1 flex-col-reverse items-center pt-5 pb-[clamp(32px,6vh,64px)] short:pb-7 small-height:pt-4 small-height:pb-5"
    >
      <div className="flex w-[min(470px,100%-20px)] items-center rounded-[22px] border border-glass-rim bg-surface/90 p-[5px] shadow-[0_0_0_1px_#0001,0_2px_5px_#0002,0_14px_36px_-4px_#0005] backdrop-blur-[16px]">
        <div role="toolbar" aria-label="Preview a capture mode" onKeyDown={onKeyDown}
          className="relative grid min-w-0 flex-1 grid-cols-5">
          {tools.map((tool, i) => (
            <button
              type="button"
              key={tool.name}
              aria-label={tool.name}
              aria-pressed={index === i}
              tabIndex={index === i ? 0 : -1}
              onClick={() => selectTool(i)}
              className={`press rounded-2xl hover:bg-ink/[0.075] focus-visible:outline-offset-1 ${toolStyle}`}
            >
              <ToolLabel {...tool} />
            </button>
          ))}
          {/* A single moving mask keeps the label and its background in sync. */}
          <div
            aria-hidden
            className="pointer-events-none absolute inset-0 grid grid-cols-5 bg-ink text-paper motion-safe:transition-[clip-path] motion-safe:duration-200 motion-safe:ease-[var(--ease-move)]"
            style={{ clipPath: `inset(0 ${(tools.length - 1 - index) * 100 / tools.length}% 0 ${index * 100 / tools.length}% round 16px)` }}
          >
            {tools.map((tool) => (
              <span key={tool.name} className={toolStyle}><ToolLabel {...tool} /></span>
            ))}
          </div>
        </div>
        <span className="mx-1 h-7 w-px bg-ink/15 phone:mx-0.5" aria-hidden />
        <button
          type="button"
          onClick={toggleTour}
          aria-label={tour === "playing" ? "Pause capture demo" : "Play capture demo"}
          aria-describedby="tour-description"
          className={`press w-[15%] min-w-11 rounded-2xl hover:bg-ink/[0.075] focus-visible:outline-offset-1 ${toolStyle}`}
        >
          {tour === "playing" ? <CirclePause size={19} aria-hidden /> : <CirclePlay size={19} aria-hidden />}
          {tour === "playing" ? "Pause" : tour === "paused" ? "Play" : "Demo"}
        </button>
        <span id="tour-description" className="sr-only">
          The walkthrough selects a region with Control Shift 4, opens its preview, draws an arrow and simulates copying the annotated screenshot.
          Choose a capture mode or move the frame to try it yourself.
        </span>
      </div>
      <div className="relative mb-6 min-h-[160px] w-full flex-1 small-height:mb-4 small-height:min-h-[136px]">
        <div
          className={`absolute inset-0 ${mode === "Area" ? "" : "invisible"} ${tour === "manual" ? "" : "opacity-0"}`}
          inert={mode !== "Area"}
        >
          <AreaDemo onTakeOver={tour === "manual" ? undefined : () => setTour("manual")} />
        </div>
        {tour !== "manual" && <CaptureTour paused={tour === "paused"} />}
        {mode !== "Area" && (
          <div key={mode} className="absolute inset-0 grid place-items-center transition-[opacity,transform] duration-180 ease-[var(--ease-out)] starting:opacity-0 motion-safe:starting:scale-[0.98]">
            <Example mode={mode} />
          </div>
        )}
      </div>
    </div>
  );
}
