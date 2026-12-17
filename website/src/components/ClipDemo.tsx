"use client";

import { useEffect, useState } from "react";
import { MousePointer2, Pause, Play, RotateCcw } from "lucide-react";
import styles from "./Illustrations.module.css";

const slides = [
  { title: "Alpine light", crop: "bg-position-[20%_77%] bg-size-[130%]" },
  { title: "By the lake", crop: "bg-position-[55%_94%] bg-size-[215%]" },
  { title: "The summit", crop: "bg-position-[98%_30%] bg-size-[180%]" },
];
const secondsPerSlide = 4;
const duration = slides.length * secondsPerSlide;
const percent = (seconds: number) => `${seconds / duration * 100}%`;
const clock = (seconds: number) => `00:${String(Math.floor(seconds)).padStart(2, "0")}`;

export function ClipDemo() {
  const [start, setStart] = useState(2);
  const [end, setEnd] = useState(10);
  const [position, setPosition] = useState(start);
  const [playingSince, setPlayingSince] = useState<number | null>(null);
  const playing = playingSince !== null;
  const slide = slides[Math.min(slides.length - 1, Math.floor(position / secondsPerSlide))];
  const phase = position / secondsPerSlide * Math.PI;

  useEffect(() => {
    if (playingSince === null) return;
    const timer = window.setInterval(() => {
      const time = (performance.now() - playingSince) / 1000;
      setPosition(Math.min(time, end));
      if (time >= end) setPlayingSince(null);
    }, 60);
    const pause = () => { if (document.hidden) setPlayingSince(null); };
    document.addEventListener("visibilitychange", pause);
    return () => {
      window.clearInterval(timer);
      document.removeEventListener("visibilitychange", pause);
    };
  }, [playingSince, end]);

  function togglePlayback() {
    if (playing) {
      setPlayingSince(null);
      return;
    }
    const from = position >= end ? start : position;
    setPosition(from);
    setPlayingSince(performance.now() - from * 1000);
  }

  function trim(from: number, to: number, preview: number) {
    setPlayingSince(null);
    setStart(from);
    setEnd(to);
    setPosition(preview);
  }

  return (
    <div role="group" aria-label="Trim a sample screen recording" className={`${styles.studio} grid min-w-0 place-items-center overflow-hidden rounded-[24px] py-[9%] phone:rounded-[18px]`}>
      <div className="relative w-[83%] overflow-hidden rounded-2xl bg-[#17191f] text-white shadow-[0_22px_38px_-6px_#0b103e77,0_4px_8px_#080d232b] ring-1 ring-white/30 compact:w-[90%] phone:rounded-xl">
        <div className="relative grid h-9 place-items-center text-xs font-medium text-white/85 phone:h-8 phone:text-[11px]">
          <span aria-hidden className="absolute left-3 flex gap-1.5">
            <span className="size-2.5 rounded-full bg-[#ff5f57] phone:size-2" />
            <span className="size-2.5 rounded-full bg-[#febc2e] phone:size-2" />
            <span className="size-2.5 rounded-full bg-[#28c840] phone:size-2" />
          </span>
          Review recording
        </div>
        <div aria-hidden className={`landscape pointer-events-none relative grid aspect-[2.1] place-items-center overflow-hidden ${slide.crop}`}>
          <div className="absolute inset-0 bg-linear-to-b from-[#080e24]/15 via-[#080e24]/30 to-[#080e24]/10" />
          <div className="relative text-center text-white drop-shadow-md">
            <span className="block text-[10px] font-medium tracking-[0.24em] uppercase phone:text-[8px]">Field notes</span>
            <span className="font-serif text-[clamp(34px,5.2vw,66px)] leading-[1.1] tracking-[-0.055em] italic">{slide.title}</span>
          </div>
          <div
            className={`absolute inset-0 motion-reduce:transform-none! ${playing ? "motion-safe:transition-transform motion-safe:duration-[60ms] motion-safe:ease-linear" : ""}`}
            style={{ transform: `translate(${-18 * (1 + Math.cos(phase))}%, ${8 * Math.sin(phase)}%)` }}
          >
            <MousePointer2 size={24} className="absolute top-[71%] left-[81%] fill-black drop-shadow-md phone:size-5" />
          </div>
        </div>
        <div className="px-[18px] pt-4 pb-1 phone:pt-3">
          <div className="relative h-11 phone:h-9">
            <div aria-hidden className="flex size-full overflow-hidden rounded-md">
              {slides.map(({ title, crop }) => (
                <div key={title} className="grid flex-1 grid-cols-3">
                  {[0, 1, 2].map(n => <span key={n} className={`landscape border-r border-black/20 ${crop}`} />)}
                </div>
              ))}
              <div className="absolute inset-0 overflow-hidden rounded-md">
                <span
                  className="absolute inset-y-0 rounded-[5px] border-[3px] border-[#ffcd41] shadow-[0_0_0_100vmax_#080a12aa]"
                  style={{ left: percent(start), right: percent(duration - end) }}
                />
                <span className="absolute inset-y-0 w-0.5 bg-white shadow-sm" style={{ left: percent(position) }} />
              </div>
            </div>
            {/* Each range ends one second short of the opposite handle. */}
            <input
              type="range" aria-label="Clip start" aria-valuetext={start === 1 ? "1 second" : `${start} seconds`}
              className={`${styles.handle} left-0`}
              style={{ width: `calc(${percent(end - 1)} + 36px)` }}
              min={0} max={end - 1} value={start}
              onChange={e => trim(e.target.valueAsNumber, end, e.target.valueAsNumber)}
            />
            <input
              type="range" aria-label="Clip end" aria-valuetext={end === 1 ? "1 second" : `${end} seconds`}
              className={`${styles.handle} right-0`}
              style={{ width: `calc(${percent(duration - start - 1)} + 36px)` }}
              min={start + 1} max={duration} value={end}
              onChange={e => trim(start, e.target.valueAsNumber, e.target.valueAsNumber)}
            />
          </div>
          <div className="-mx-2 flex h-12 items-center gap-1 text-xs text-white/80 tabular-nums phone:gap-0.5">
            <button type="button" onClick={togglePlayback} aria-label={playing ? "Pause clip" : "Play clip"}
              className="press grid size-11 place-items-center rounded-xl text-white outline-white hover:bg-white/10 focus-visible:-outline-offset-2">
              {playing ? <Pause size={17} fill="currentColor" /> : <Play size={17} fill="currentColor" />}
            </button>
            <span>{clock(start)} – {clock(end)}</span>
            <span className="ml-auto text-white" aria-live="polite">{end - start}s clip</span>
            <button type="button" aria-label="Reset trim" onClick={() => trim(0, duration, 0)}
              className="press grid size-11 place-items-center rounded-xl text-white outline-white hover:bg-white/10 focus-visible:-outline-offset-2">
              <RotateCcw size={16} />
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
