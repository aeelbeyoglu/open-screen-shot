import Image from "next/image";
import { MousePointer2, Play, TrainFront } from "lucide-react";
import type { Cover } from "@/lib/blog";
import styles from "./GuideCover.module.css";

function Handles() {
  return <><i /><i /><i /><i /></>;
}

function Selection({ logo = false }: { logo?: boolean }) {
  return (
    <div className={styles.selection}>
      <Handles />
      {logo && <Image src="/images/icon.png" alt="" width={136} height={136} loading="eager" />}
      <span className="glass-hud">{logo ? "420 × 250" : "640 × 360"}</span>
    </div>
  );
}

function Ticket() {
  return (
    <div className={styles.railTicket}>
      <div className="flex items-center gap-[1.5cqw] bg-[#bc3925] px-[4cqw] py-[1.3cqw] text-[3cqw] font-medium text-white">
        <TrainFront size="1.1em" /> Alpine Rail
      </div>
      <div className="px-[4cqw] py-[2.7cqw] text-[5.9cqw] leading-[1.1] font-[560] tracking-[-0.05em]">Bern → Zürich</div>
      <div className="ml-[4cqw] w-fit rounded-sm border border-[#669be9] bg-[#cbe0ff] px-[1cqw] font-mono text-[4cqw]">ALP-7482-16</div>
      <div className={styles.barcode} />
    </div>
  );
}

function Movie() {
  return (
    <div className={styles.player}>
      <div className={styles.video}>
        <Play className="glass-hud size-[10cqw] rounded-full fill-white p-[2.9cqw]" />
      </div>
      <div className={styles.timeline} />
    </div>
  );
}

function Redaction() {
  return (
    <div className={styles.contact}>
      <span className="grid size-[14cqw] place-items-center rounded-full bg-[#f8cabe] text-[4.6cqw]">MC</span>
      <div>
        Mira Chen
        <div className={styles.redacted}>
          <Handles />
          <MousePointer2 className="absolute top-[65%] left-[96%] size-[10cqw] fill-black text-white drop-shadow-md" />
        </div>
      </div>
    </div>
  );
}

const illustrations = { capture: <Selection />, about: <Selection logo />, movie: <Movie />, ticket: <Ticket />, private: <Redaction /> };

export function GuideCover({ cover, className }: { cover: Cover | "about"; className: string }) {
  return (
    <div aria-hidden="true" className={`${styles.art} ${styles[cover]} ${className}`}>
      {illustrations[cover]}
    </div>
  );
}
