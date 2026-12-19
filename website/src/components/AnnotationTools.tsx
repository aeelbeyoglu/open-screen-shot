import { ArrowUpRight, CircleFadingPlus, Highlighter, MousePointer2, Square, Type } from "lucide-react";

/** Illustrated editor controls for the tour and feature card. */
export function AnnotationTools() {
  return (
    <div aria-hidden className="glass flex h-[34px] shrink-0 items-center gap-2.5 rounded-full pr-3 pl-1">
      <MousePointer2 size={15} className="ml-1.5 hidden @min-[352px]:block" />
      <span className="glass-selected grid size-[26px] place-items-center rounded-full">
        <ArrowUpRight size={17} />
      </span>
      <Square size={14} />
      <Highlighter size={15} className="hidden @min-[304px]:block" />
      <Type size={16} />
      <CircleFadingPlus size={16} className="hidden @min-[264px]:block" />
      <span className="h-4 w-px bg-ink/15" />
      <span className="size-3.5 rounded-full bg-annotation ring-1 ring-ink/20" />
    </div>
  );
}
