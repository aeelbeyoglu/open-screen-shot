import { ArrowRight, ArrowUpRight, BookOpen, LockKeyhole, Mail, PencilLine } from "lucide-react";
import { EditorialSchema } from "@/components/EditorialSchema";
import { Byline } from "@/components/GuideCard";
import { GuideCover } from "@/components/GuideCover";
import { productName, releaseNotes, repository } from "@/data/product";
import { publisher } from "@/data/site";
import { aboutPage, editorialMetadata } from "@/lib/editorial";
import styles from "./about.module.css";

export const metadata = editorialMetadata(aboutPage);

const writer = "Fatih İnci";
const resources = [
  { label: "Privacy Policy", description: "What stays on your Mac", url: "/privacy", icon: LockKeyhole },
  { label: "Terms of Use", description: "Using the app and website", url: "/terms", icon: BookOpen },
  { label: "Report a bug", description: "Share steps on GitHub", url: repository + "/issues", icon: PencilLine },
  { label: "Report a security issue", description: "Contact the publisher privately", url: repository + "/blob/main/SECURITY.md", icon: Mail },
];

export default function AboutPage() {
  return (
    <main id="top" className="editorial-wrap">
      <EditorialSchema page={aboutPage} writer={writer} />
      <div className="text-center">
        <h1 className="editorial-title">About <span className="inline-block">{productName}</span></h1>
        <p className="mx-auto mt-4 mb-10 max-w-[620px] text-xl leading-normal text-balance text-muted phone:mb-6 phone:text-[17px]">
          We make a free Mac menu bar app for screenshots and screen recordings. The app processes your captures on your Mac without uploading them.
        </p>
        <GuideCover cover="about" className="h-[clamp(280px,33vw,410px)] rounded-[26px] phone:h-[235px] phone:rounded-[18px]" />
      </div>
      <section className={styles.split}>
        <h2><span className="eyebrow">Our story</span>Why we built it</h2>
        <div>
          <p>
            You spot a bug, draw an arrow next to it, and drop the screenshot into a message.
            We built Open Screen Shot around those few seconds. You can do it all from the menu bar without signing in or uploading the image.
          </p>
          <p>
            <a href="https://github.com/aeelbeyoglu">Emre Elbeyoglu</a> published the <a href={repository}>project on GitHub</a>.
            You can read the Swift source, build the app yourself, or try the free beta on an Apple silicon Mac running macOS 15 or later.
          </p>
          <div className="mt-6 flex flex-wrap items-center gap-6 text-[15px] font-[540] phone:gap-4">
            <a href="/#install" className="glass-action press inline-flex items-center gap-2 px-5 py-3">
              Get the Mac app <ArrowRight size={17} aria-hidden />
            </a>
            <a href={releaseNotes} className="inline-flex items-center gap-2 text-accent hover:underline">
              Release notes <ArrowUpRight size={17} aria-hidden />
            </a>
          </div>
        </div>
      </section>
      <section id="team" className={styles.split}>
        <h2><span className="eyebrow">Publisher</span>Who’s behind the app</h2>
        <div>
          <p>
            <a href={publisher.url}>{publisher.name}</a>, a software company in {publisher.city}, Türkiye, publishes Open Screen Shot and this website.
          </p>
          <address className="mt-5 text-base leading-relaxed text-tone not-italic">
            {publisher.street}<br />
            {publisher.city}, Türkiye · MERSİS {publisher.mersis}<br />
            <a href={`mailto:${publisher.email}`}>{publisher.email}</a>
          </address>
        </div>
      </section>
      <section className={styles.split}>
        <h2><span className="eyebrow">On the blog</span>How we write guides</h2>
        <div>
          <div className="mb-4 text-[15px]"><Byline name={writer} detailed /></div>
          <p>
            Our <a href="/blog">Mac capture guides</a> follow the app’s menu commands, keyboard shortcuts and <a href={releaseNotes}>release notes</a>.
            The examples use sample content you can try yourself.
          </p>
          <p>
            Found a step that doesn’t match your copy? <a href={`mailto:${publisher.email}`}>Email us</a> the page link and your app and macOS versions.
            Please leave private screenshots out of public reports.
          </p>
        </div>
      </section>
      <nav aria-label="Resources" className="mt-5 grid grid-cols-2 gap-x-10 single:grid-cols-1">
        {resources.map(({ label, url, description, icon: Icon }) => (
          <a key={url} href={url} className="flex items-center gap-4 border-b border-edge py-[22px] text-[17px] font-medium hover:text-accent">
            <Icon size={22} className="text-accent" aria-hidden />
            <span>{label}<span className="block text-sm font-normal text-muted">{description}</span></span>
            {url.startsWith("/") ? <ArrowRight className="ml-auto" size={18} aria-hidden /> : <ArrowUpRight className="ml-auto" size={18} aria-hidden />}
          </a>
        ))}
      </nav>
    </main>
  );
}
