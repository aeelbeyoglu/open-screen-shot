import { downloadUrl } from "@/data/product";
import { AppleIcon } from "./icons";

export function DownloadButton() {
  return (
    <a
      href={downloadUrl}
      className="glass-action press inline-flex h-[50px] items-center gap-[9px] px-6 text-[16px] font-[570] tracking-[-0.02em] phone:h-12 phone:text-[15px]"
    >
      <AppleIcon className="size-5 -translate-y-px" />
      Download for Mac
    </a>
  );
}
