import Image from "next/image";
import { DownloadButton } from "./DownloadButton";
import { productName, version } from "@/data/product";

export function Download() {
  return (
    <section
      id="install"
      aria-labelledby="download-title"
      className="section-panel relative isolate flex min-h-[clamp(560px,100vh-96px,820px)] flex-col items-center justify-center overflow-hidden bg-sub px-5 pt-[120px] pb-[170px] text-center phone:min-h-[clamp(500px,100svh-84px,760px)] phone:pt-24 phone:pb-32 phone:small-height:pb-20"
    >
      <div
        aria-hidden
        className="landscape absolute inset-x-0 bottom-0 -z-10 h-[62%] bg-position-[center_42%] mask-t-from-0% mask-t-to-90% phone:small-height:h-[48%]"
      />
      <Image
        src="/images/icon.png"
        alt=""
        width={84}
        height={84}
        className="drop-shadow-[0_6px_10px_#0002] phone:size-16"
      />
      <h2 className="section-heading mt-7 mb-5" id="download-title">
        {productName}
        <span className="block text-tone">for macOS.</span>
      </h2>
      <p className="mb-7 text-balance text-tone phone:text-[14px]">
        Free beta {version} · macOS 15+ · Apple silicon
        <span className="mt-1 block text-sm">Signed with Developer ID and notarized by Apple.</span>
      </p>
      <DownloadButton />
    </section>
  );
}
