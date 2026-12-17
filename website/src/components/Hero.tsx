import { CaptureDemo } from "./CaptureDemo";
import { DownloadButton } from "./DownloadButton";

export function Hero() {
  return (
    <section
      aria-labelledby="intro"
      className="hero-sky section-panel relative isolate flex min-h-[clamp(600px,100vh-16px,1100px)] flex-col overflow-hidden text-center phone:min-h-[clamp(560px,100svh-12px,920px)]"
    >
      <div className="px-6 pt-[clamp(112px,19vh-20px,190px)] compact:pt-[clamp(108px,15vh,156px)] phone:px-3 phone:pt-[clamp(100px,15svh,142px)] small-height:pt-24">
        <h1
          id="intro"
          className="text-[clamp(56px,5.1vw,76px)] leading-[1.025] font-[530] tracking-[-0.055em] compact:text-[clamp(46px,7.5vw,58px)] short:text-[52px] phone:text-[clamp(27px,9.65vw,48px)] phone:leading-[1.06]"
        >
          Capture your screen.
          <span className="block text-tone">Keep it on your Mac.</span>
        </h1>
        <p className="mx-auto mt-5 mb-6 max-w-[490px] text-[18px] leading-[1.5] text-balance short:mt-4 short:mb-5 phone:max-w-[342px] phone:text-[16px] small-height:mt-3 small-height:mb-4 small-height:text-[14px]">
          Take screenshots, add notes, copy text from images, and record your screen from the Mac menu bar.
        </p>
        <DownloadButton />
      </div>
      <CaptureDemo />
    </section>
  );
}
