import {
  ArrowUpRight, CircleFadingPlus, Copy, Highlighter, LockKeyhole,
  MousePointer2, Pause, Pin, Play, ScanText, Square, Type,
} from "lucide-react";
import type { Feature } from "@/types";

export function SelectionExample() {
  return (
    <div className="selection-frame grid h-[57%] w-[59%] shadow-[0_0_0_100vmax_#08132245]">
      <span className="absolute -top-1 -right-1 size-2 rounded-full bg-white shadow-sm" />
      <span className="absolute -bottom-1 -left-1 size-2 rounded-full bg-white shadow-sm" />
      <span className="absolute right-2.5 bottom-2.5 rounded-md bg-black/65 px-2 py-1 text-[11px] leading-none font-medium tracking-normal text-white">
        820 × 462
      </span>
      <MousePointer2 className="absolute -right-[14px] -bottom-[14px] size-5 fill-black text-white drop-shadow-sm" />
    </div>
  );
}

function AnnotationExample() {
  return (
    <>
      <div className="scene-glass absolute top-[10%] flex items-center gap-3 px-2.5 py-2">
        <ArrowUpRight size={18} className="rounded bg-ink text-paper" />
        <Square size={15} />
        <Type size={16} />
        <Highlighter size={15} />
        <CircleFadingPlus size={17} />
        <span className="h-4 w-px bg-edge" />
        <span className="size-3.5 rounded-full bg-[#ff4f36] ring-1 ring-black/10" />
      </div>
      <svg className="absolute inset-0 size-full drop-shadow-sm" viewBox="0 0 320 180" fill="none">
        <path d="M98 126 Q143 69 218 79 M200 68 L218 79 L202 91" stroke="#ff4f36" strokeWidth="4" strokeLinecap="round" strokeLinejoin="round" />
        <circle cx="86" cy="139" r="12" fill="#e03522" />
        <text x="86" y="144" textAnchor="middle" fontWeight="600" fontSize="14" fill="white">1</text>
      </svg>
    </>
  );
}

function TextExample() {
  return (
    <div className="scene-glass w-[80%] max-w-[245px] px-4 py-3.5 text-sm phone:px-3 phone:py-2.5 phone:text-[13px]">
      <div className="flex items-center gap-2 font-medium">
        <ScanText size={16} /> Recognized text
        <Copy className="ml-auto text-muted" size={15} />
      </div>
      <div className="mt-3 rounded-md border border-edge bg-fill px-2.5 py-2 leading-5">
        <span className="bg-[#b7dbff] text-[#172c49] dark:bg-[#234f82] dark:text-white">
          Summit trail<br />2,486 meters
        </span>
      </div>
    </div>
  );
}

function PinExample() {
  return (
    <div className="landscape relative aspect-[1.56] w-[58%] rounded-xl bg-size-[155%] bg-position-[85%_50%] shadow-[0_18px_36px_#0004] ring-1 ring-white/40">
      <span className="scene-glass absolute -top-2.5 -right-2.5 grid size-9 place-items-center rounded-full">
        <Pin size={16} className="rotate-[30deg] fill-current" />
      </span>
      <span className="absolute bottom-2.5 left-2.5 flex items-center gap-1.5 rounded-full border border-white/20 bg-black/65 px-2 py-1 text-[11px] font-medium text-white">
        <LockKeyhole size={11} /> Locked
      </span>
    </div>
  );
}

function RecordingExample() {
  return (
    <div className="flex items-center gap-3 rounded-full border border-white/20 bg-black/75 py-2 pr-2 pl-4 text-white shadow-lg backdrop-blur-md">
      <span className="size-2.5 rounded-full bg-red-500" />
      <span className="text-sm font-medium tabular-nums">00:24</span>
      <svg className="mx-1 h-6 w-[50px] stroke-white/75" viewBox="0 0 50 24" strokeWidth="2" strokeLinecap="round">
        <path d="M1 11v2m4-4v6m4-9v12m4-10v8m4-12v16m4-19v22m4-16v10m4-7v4m4-8v12m4-10v8m4-11v14m4-10v6m4-4v2" />
      </svg>
      <Pause size={14} fill="currentColor" />
      <span className="grid size-8 place-items-center rounded-full bg-white/20">
        <Square size={12} fill="currentColor" />
      </span>
    </div>
  );
}

function HistoryExample() {
  return (
    <div className="scene-glass w-[80%] max-w-[310px] p-3.5">
      <div className="mb-3 flex items-center justify-between text-sm font-medium">
        Capture History <span className="text-xs font-normal text-muted">Today</span>
      </div>
      <div className="grid grid-cols-3 gap-2">
        <div className="landscape aspect-[1.25] rounded-md bg-size-[235%] bg-position-[98%_22%]" />
        <div className="landscape grid aspect-[1.25] place-items-center rounded-md">
          <Play size={20} fill="white" className="rounded-full bg-black/50 p-1 text-white" />
        </div>
        <div className="landscape aspect-[1.25] rounded-md bg-size-[230%] bg-position-[52%_92%]" />
      </div>
    </div>
  );
}

const illustrations = {
  area: SelectionExample,
  markup: AnnotationExample,
  text: TextExample,
  pin: PinExample,
  record: RecordingExample,
  history: HistoryExample,
} satisfies Record<Feature["id"], React.ComponentType>;

export function FeatureExample({ id }: Pick<Feature, "id">) {
  const Example = illustrations[id];
  const backgrounds = {
    area: "landscape",
    markup: "landscape bg-size-[135%] bg-position-[95%_40%]",
    text: "[background-image:var(--mist)]",
    pin: "bg-sub",
    record: "landscape bg-size-[170%] bg-position-[15%_85%]",
    history: "[background-image:var(--mist)]",
  };
  return (
    <div
      aria-hidden
      className={`relative isolate grid aspect-[1.78] max-h-[320px] w-full place-items-center overflow-hidden rounded-[11px] ${backgrounds[id]}`}
    >
      {id === "pin" && <div className="landscape absolute -inset-6 -z-10 opacity-60 blur-[12px]" />}
      <Example />
    </div>
  );
}
