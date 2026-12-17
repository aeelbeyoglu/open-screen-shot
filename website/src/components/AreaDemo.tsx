"use client";

import { useLayoutEffect, useRef, useState, type KeyboardEvent, type PointerEvent } from "react";
import { adjustFrame, initialFrame, type Bounds, type Frame, type Handle } from "@/lib/selection";

const handles = {
  nw: "-top-4 -left-4 cursor-nwse-resize",
  ne: "-top-4 -right-4 cursor-nesw-resize",
  sw: "-bottom-4 -left-4 cursor-nesw-resize",
  se: "-bottom-4 -right-4 cursor-nwse-resize",
} as const;

interface Drag {
  pointer: number;
  start: Frame;
  x: number;
  y: number;
  handle: Handle;
}

export function AreaDemo({ onTakeOver }: { onTakeOver?: () => void }) {
  const stage = useRef<HTMLDivElement>(null);
  const drag = useRef<Drag | null>(null);
  const bounds = useRef<Bounds>({ width: 0, height: 0 });
  const [frame, setFrame] = useState<Frame>();
  const [dragging, setDragging] = useState(false);

  useLayoutEffect(() => {
    const node = stage.current!;
    const measure = () => {
      drag.current = null;
      setDragging(false);
      bounds.current = { width: node.clientWidth, height: node.clientHeight };
      setFrame(initialFrame(bounds.current));
    };
    measure();
    const observer = new ResizeObserver(measure);
    observer.observe(node);
    return () => observer.disconnect();
  }, []);

  function start(event: PointerEvent<HTMLDivElement>) {
    if (drag.current || !frame || event.button !== 0 || !event.isPrimary) return;
    // Let a swipe scroll through the walkthrough. A tap activates the frame.
    if (onTakeOver && event.pointerType === "touch") return;
    onTakeOver?.();
    const target = (event.target as Element).closest<HTMLElement>("[data-corner]");
    const handle = (target?.dataset.corner ?? "move") as Handle;
    event.currentTarget.setPointerCapture(event.pointerId);
    setDragging(true);
    drag.current = { pointer: event.pointerId, start: frame, handle, x: event.clientX, y: event.clientY };
  }

  function move(event: PointerEvent<HTMLDivElement>) {
    const active = drag.current;
    if (active?.pointer !== event.pointerId) return;
    setFrame(adjustFrame(
      active.start, active.handle, event.clientX - active.x, event.clientY - active.y, bounds.current,
    ));
  }

  function finish(event: PointerEvent<HTMLDivElement>) {
    if (drag.current?.pointer !== event.pointerId) return;
    drag.current = null;
    setDragging(false);
  }

  function onKeyDown(event: KeyboardEvent<HTMLDivElement>) {
    if (!frame || event.metaKey || event.ctrlKey) return;
    if (event.key === "Escape") {
      drag.current = null;
      setDragging(false);
      setFrame(initialFrame(bounds.current));
      return;
    }
    const dx = Number(event.key === "ArrowRight") - Number(event.key === "ArrowLeft");
    const dy = Number(event.key === "ArrowDown") - Number(event.key === "ArrowUp");
    if (!dx && !dy) return;
    event.preventDefault();
    const step = event.altKey ? 1 : 8;
    setFrame(adjustFrame(frame, event.shiftKey ? "se" : "move", dx * step, dy * step, bounds.current));
  }

  const inside = frame && (frame.left + frame.width + 100 > bounds.current.width ||
    frame.top + frame.height + 7 > bounds.current.height);

  return (
    <div ref={stage} className="absolute inset-0">
      <div
        role="group"
        tabIndex={0}
        aria-label="Example capture area"
        aria-describedby="area-help"
        onFocus={onTakeOver}
        onClick={onTakeOver}
        onPointerDown={start}
        onPointerMove={move}
        onPointerUp={finish}
        onPointerCancel={finish}
        onLostPointerCapture={finish}
        data-dragging={dragging}
        onKeyDown={onKeyDown}
        className={`group absolute cursor-grab border border-white bg-white/[0.025] data-[dragging=true]:cursor-grabbing shadow-[0_0_0_1px_#091b2c36,inset_0_0_0_1px_#091b2c20,0_10px_45px_#07192610] outline-white select-none ${onTakeOver ? "touch-auto" : "touch-none"} ${frame ? "" : "top-1/2 left-1/2 h-[calc(100%-28px)] max-h-[252px] w-[72%] max-w-[504px] -translate-x-1/2 -translate-y-1/2 phone:max-h-[189px] phone:w-[74%]"}`}
        style={frame}
      >
        <span className="sr-only" id="area-help">
          Drag the frame or use arrow keys to move. Drag a corner or hold Shift with arrow
          keys to resize. Press Escape to reset.
        </span>
        {Object.entries(handles).map(([corner, position]) => (
          <span key={corner} data-corner={corner} className={`absolute grid size-8 place-items-center ${position}`}>
            {corner === "se" ? (
              <svg aria-hidden="true" className="size-[29px] drop-shadow-[0_1px_2px_#0009] group-hover:hidden group-focus-visible:hidden group-data-[dragging=true]:hidden" viewBox="0 0 30 30">
                <path stroke="white" strokeWidth="3" d="M15 0v30 M0 15h30" />
                <path stroke="black" strokeWidth="1.6" d="M15 0v30 M0 15h30" />
              </svg>
            ) : null}
            <span className={`size-2 rounded-full bg-white shadow-[0_1px_4px_#0005] ${corner === "se" ? "hidden group-hover:block group-focus-visible:block group-data-[dragging=true]:block" : ""}`} />
          </span>
        ))}
        <span
          aria-hidden
          className={`pointer-events-none absolute inset-0 grid place-items-center opacity-0 transition-opacity duration-150 ${frame && frame.width > 210 && frame.height > 100 && !dragging ? "group-hover:opacity-100 group-focus-visible:opacity-100" : ""}`}
        >
          <span className="rounded-full bg-black/60 px-3 py-1.5 text-xs font-medium text-white backdrop-blur-md">
            <span className="group-focus-visible:hidden">Drag to move or resize</span>
            <span className="hidden group-focus-visible:block">Arrows to move · ⇧ to resize</span>
          </span>
        </span>
        <span
          className={`pointer-events-none absolute rounded-md bg-[#11151cde] px-2 py-1 text-[11px] leading-[14px] font-medium tracking-normal whitespace-nowrap text-white tabular-nums shadow-sm ring-1 ring-white/15 ${inside ? "right-[14px] bottom-[12px]" : "-bottom-[27px] left-[calc(100%+9px)] compact:right-[11px] compact:bottom-[9px] compact:left-auto"}`}
        >
          {frame ? `${frame.width} × ${frame.height}` : "Area"}
        </span>
      </div>
    </div>
  );
}
