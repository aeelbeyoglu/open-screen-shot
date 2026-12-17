import { CirclePause, Languages, Mic, MousePointer2, QrCode, ScanText } from "lucide-react";
import { ClipDemo } from "./ClipDemo";
import { TicketDemo } from "./TicketDemo";

const spotlights = [
  {
    id: "recording",
    label: "Screen recording",
    title: "Record a demo.",
    detail: "Trim it to fit.",
    copy: "Walk a teammate through a bug or a new feature. Set the start and end points and save a shorter MP4 alongside the original.",
    points: [
      [Mic, "Record your mic and system audio"],
      [MousePointer2, "Show or hide the pointer"],
      [CirclePause, "Pause between steps"],
    ],
    Demo: ClipDemo,
  },
  {
    id: "recognition",
    label: "Text recognition",
    title: "Copy text you",
    detail: "can’t select.",
    copy: "Grab a booking code from a ticket or an error message from a paused video. Check the text and fix any typos before you copy it.",
    points: [
      [ScanText, "Recognize text on your Mac"],
      [Languages, "Choose a language and scan again"],
      [QrCode, "Read QR codes as plain text"],
    ],
    Demo: TicketDemo,
  },
] as const;

export function FeatureSpotlights() {
  return (
    <div className="section-wrap grid gap-24 pt-0 compact:gap-16 compact:pt-0 phone:gap-14 phone:pt-0">
      {spotlights.map(({ id, label, title, detail, copy, points, Demo }) => (
        <section
          key={id}
          id={id}
          aria-labelledby={`${id}-title`}
          className={`grid scroll-mt-28 items-center gap-16 compact:gap-8 single:grid-cols-1 single:gap-6 ${id === "recording" ? "grid-cols-[2fr_3fr]" : "grid-cols-[3fr_2fr]"}`}
        >
          <div className={id === "recognition" ? "min-[740px]:col-start-2 min-[740px]:row-start-1" : ""}>
            <p className="eyebrow">{label}</p>
            <h2 id={`${id}-title`} className="section-heading mt-4 mb-5">
              {title} <span className="block text-tone">{detail}</span>
            </h2>
            <p className="text-[17px] leading-[1.55] text-pretty text-muted compact:text-[15px]">{copy}</p>
            <ul className="mt-7 grid gap-3.5 text-[15px] font-medium compact:mt-5 compact:gap-3 compact:text-sm">
              {points.map(([Icon, point]) => (
                <li key={point} className="flex items-start gap-3">
                  <Icon size={19} className="mt-0.5 text-accent" aria-hidden /> {point}
                </li>
              ))}
            </ul>
          </div>
          <Demo />
        </section>
      ))}
    </div>
  );
}
