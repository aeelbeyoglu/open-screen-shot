"use client";

import { useEffect, useRef, useState } from "react";
import { ArrowRight, Check, Copy, ScanText, TrainFront } from "lucide-react";
import styles from "./Illustrations.module.css";

const bookingCode = "ALP-7482-16";

function Ticket() {
  return (
    <div aria-hidden className={styles.ticket}>
      <div>
        <div className="flex items-center gap-2 bg-[#bf3a24] px-[1.4em] py-[0.85em] font-semibold tracking-tight text-[#fffdf5]">
          <TrainFront size="1.3em" /> Alpine Rail
          <span className="ml-auto font-mono text-[0.72em] tracking-[0.12em] uppercase">Day ticket</span>
        </div>
        <div className="relative px-[1.4em] pt-[1.2em] pb-[1.4em]">
          <div className="flex items-center gap-[0.45em] text-[1.8em] leading-none font-semibold tracking-[-0.055em]">
            Bern <ArrowRight size="0.9em" /> Zürich
          </div>
          <div className="mt-[1.4em] font-mono text-[0.72em] tracking-[0.06em] uppercase">Booking code</div>
          <div className="mt-1 inline-block rounded-sm bg-[#c7defe] px-1 font-mono text-[1.12em] ring-1 ring-[#5694f0]">
            {bookingCode}
          </div>
          <svg aria-hidden viewBox="0 0 132 78" className="absolute right-0 bottom-0 w-[38%]">
            <circle cx="87" cy="26" r="18" fill="#f6ac5c" />
            <path d="M0 78 54 23 71 39 111 6 132 28V78Z" fill="#9ec1d1" />
            <path d="M41 78 82 34 93 45 116 23 132 41V78Z" fill="#436c89" />
            <path d="M43 78 65 53 77 63 107 38 132 62V78Z" fill="#1d3e54" />
          </svg>
        </div>
        <div className="border-t border-dashed border-[#233d542e] px-[1.4em] py-[1em]">
          <div className={`${styles.barcode} h-[2.2em]`} />
        </div>
      </div>
    </div>
  );
}

export function TicketDemo() {
  const field = useRef<HTMLInputElement>(null);
  const [code, setCode] = useState(bookingCode);
  const [result, setResult] = useState<"ready" | "copied" | "selected">("ready");

  useEffect(() => {
    if (result === "ready") return;
    const timer = window.setTimeout(() => setResult("ready"), 2000);
    return () => window.clearTimeout(timer);
  }, [result]);

  async function copy() {
    const input = field.current!;
    try {
      await navigator.clipboard.writeText(code);
      if (input.value === code) setResult("copied");
    } catch {
      if (input.value !== code) return;
      input.focus();
      input.select();
      setResult("selected");
    }
  }

  return (
    <div className={`${styles.ticketScene} flex min-w-0 flex-col justify-center overflow-hidden rounded-[24px] pt-[13%] pb-[10%] phone:rounded-[18px]`}>
      <Ticket />
      <div className="glass relative z-10 -mt-[11%] mr-[9%] w-[61%] min-w-[276px] self-end rounded-[22px] p-4 compact:mr-[6%] compact:w-[72%] phone:min-w-0 phone:w-[88%] phone:p-3">
        <div className="mb-2.5 flex items-center gap-2 text-sm font-medium">
          <ScanText size={17} aria-hidden className="text-accent" />
          Recognized text
        </div>
        <div className="flex items-center gap-2">
          <input
            ref={field} value={code}
            aria-label="Edit sample booking code"
            className="h-11 min-w-0 flex-1 rounded-lg border border-edge bg-surface px-3 text-base tracking-normal"
            spellCheck={false} autoComplete="off"
            // Keep manual copies of edited text out of document-level analytics.
            onCopyCapture={event => event.stopPropagation()}
            onChange={event => {
              setCode(event.target.value);
              setResult("ready");
            }}
          />
          <button
            type="button" onClick={copy} disabled={!code.trim()} aria-live="polite"
            className="glass-action press flex h-11 min-w-[90px] items-center justify-center gap-1.5 px-2 text-sm font-medium disabled:opacity-50"
          >
            {result === "copied" ? <Check size={15} aria-hidden /> : <Copy size={15} aria-hidden />}
            {result === "copied" ? "Copied" : result === "selected" ? "Selected" : "Copy"}
          </button>
        </div>
      </div>
    </div>
  );
}
