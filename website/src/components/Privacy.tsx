import { Clock3, LockKeyhole, MousePointer2 } from "lucide-react";

function PrivateShortcut() {
  return (
    <div className="relative flex -translate-x-1.5 items-center justify-center gap-2 pt-4 pb-7 compact:scale-90 single:scale-100">
      {["⌃", "⇧", "7"].map(key => (
        <span key={key} className="grid size-[54px] place-items-center rounded-[14px] border border-white/45 bg-linear-to-b from-white/30 to-white/10 text-[26px] font-medium shadow-[0_4px_0_#ffffff50,0_10px_16px_#15143255,inset_0_1px_0_#ffffff55]">
          {key}
        </span>
      ))}
      <span className="absolute top-[52%] left-[calc(50%+66px)] grid size-10 place-items-center rounded-full border border-white/40 bg-[#d7ebff] text-[#252b69] shadow-lg">
        <LockKeyhole size={18} />
      </span>
    </div>
  );
}

function CoveredDetail() {
  return (
    <div className="flex w-[85%] max-w-[260px] -rotate-3 items-center gap-3 rounded-2xl border border-white/60 bg-white/95 px-4 py-5 text-[#292133] shadow-[0_12px_28px_#78331824]">
      <span className="grid size-10 shrink-0 place-items-center rounded-full bg-[#f8cabe] text-sm font-medium">MC</span>
      <div className="flex-1 font-medium">
        Mira Chen
        <div className="relative mt-1.5 h-[17px] rounded-[2px] bg-[#151821] ring-1 ring-[#177aff]">
          {["-top-1 -left-1", "-top-1 -right-1", "-bottom-1 -left-1", "-right-1 -bottom-1"].map(position => (
            <span key={position} className={`absolute size-2 rounded-[2px] border border-[#177aff] bg-white ${position}`} />
          ))}
          <MousePointer2 size={26} className="absolute top-3 -right-5 fill-black text-white drop-shadow-md" />
        </div>
      </div>
    </div>
  );
}

function HistoryStack() {
  return (
    <div className="relative grid w-full max-w-[330px] place-items-center">
      <div className="landscape absolute w-[41%] -translate-x-[42%] -rotate-12 aspect-[1.35] rounded-xl border-[5px] border-white bg-size-[205%] bg-position-[10%_62%] shadow-lg" />
      <div className="landscape relative w-[41%] translate-x-[24%] rotate-[8deg] aspect-[1.35] rounded-xl border-[5px] border-white bg-size-[155%] bg-position-[95%_36%] shadow-lg" />
      <span className="scene-glass absolute bottom-0 flex translate-y-1/4 items-center gap-1.5 rounded-full px-3 py-1.5 text-xs font-medium">
        <Clock3 size={14} /> 24 hours
      </span>
    </div>
  );
}

const controls = [
  {
    title: "Private capture",
    text: "Press Control Shift 7 to skip history. A private screenshot is copied or saved only when you ask.",
    style: "bg-[radial-gradient(ellipse_at_40%_130%,#9886ed,#494f9a_40%,#1a2242_86%)] text-white",
    Illustration: PrivateShortcut,
  },
  {
    title: "Hide private info",
    text: "Cover a name or account number, then share a flattened PNG or JPEG. Editable projects retain the original.",
    style: "bg-linear-to-br from-[#fff1e1] to-[#fac6b4] dark:from-[#31252e] dark:to-[#784647]",
    Illustration: CoveredDetail,
  },
  {
    title: "Local history",
    text: "Keep screenshots and recordings on your Mac for 24 hours, 7 days or 30 days. You can also turn history off.",
    style: "bg-linear-to-br from-[#e7effa] to-[#becfea] dark:from-[#192336] dark:to-[#344865]",
    Illustration: HistoryStack,
  },
];

export function Privacy() {
  return (
    <section id="privacy" aria-labelledby="privacy-title" className="section-wrap pb-0 compact:pb-0 phone:pb-0">
      <p className="eyebrow">Privacy</p>
      <h2 id="privacy-title" className="section-heading mt-4 mb-4">Choose what to keep.</h2>
      <p className="mb-10 max-w-[540px] text-[17px] leading-[1.55] text-pretty text-muted compact:text-[15px] phone:mb-6">
        Open Screen Shot processes captures on your Mac without an account or automatic uploads.{" "}
        <a className="text-accent underline underline-offset-3" href="/privacy">Read the privacy policy</a>.
      </p>
      <div className="grid grid-cols-3 gap-5 compact:gap-3 single:grid-cols-1 single:gap-4">
        {controls.map(({ title, text, style, Illustration }) => (
          <article key={title} className={`flex flex-col overflow-hidden rounded-[24px] pt-7 shadow-[inset_0_0_0_1px_var(--edge)] compact:pt-5 phone:rounded-[18px] ${style}`}>
            <div className="px-7 compact:px-5">
              <h3 className="text-[23px] leading-[1.2] font-medium tracking-[-0.035em] compact:text-xl">{title}</h3>
              <p className="mt-2.5 text-[15px] leading-[1.55] text-pretty opacity-80 compact:text-sm">{text}</p>
            </div>
            <div aria-hidden className="mt-auto grid h-[198px] place-items-center pb-3 compact:h-[165px]">
              <Illustration />
            </div>
          </article>
        ))}
      </div>
    </section>
  );
}
