import { downloadUrl } from "@/data/product";
import { AppleIcon } from "./icons";

export function DownloadButton() {
  return (
    <a
      href={downloadUrl}
      className="press group relative isolate inline-flex h-[50px] items-center gap-[9px] rounded-full bg-ink px-6 text-[16px] font-[570] tracking-[-0.02em] text-paper shadow-[inset_0_1px_1px_#ffffff45,0_0_0_1px_#0001,0_2px_4px_#0002,0_10px_22px_-6px_#0003] phone:h-12 phone:text-[15px]"
    >
      <span aria-hidden className="absolute inset-0 -z-10 rounded-full bg-linear-to-b from-paper/15 to-transparent opacity-40 transition-opacity duration-150 group-hover:opacity-100" />
      <AppleIcon className="size-5 -translate-y-px" />
      Download for Mac
    </a>
  );
}
