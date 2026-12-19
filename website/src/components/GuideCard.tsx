import Image from "next/image";
import { ArrowRight, BookOpen, ScanText, ShieldCheck, SquareDashedMousePointer, Video } from "lucide-react";
import { getAuthor } from "@/data/authors";
import type { Post } from "@/lib/blog";
import { GuideCover } from "./GuideCover";

const icons = { capture: SquareDashedMousePointer, ticket: ScanText, movie: Video, private: ShieldCheck };

export function Byline({ name, detailed = false }: { name: string; detailed?: boolean }) {
  const author = getAuthor(name);
  const size = detailed ? 44 : 24;
  return (
    <a href={author.url} rel="author" className="relative z-1 inline-flex w-fit items-center gap-2.5 rounded-sm font-medium text-ink hover:text-accent hover:underline hover:underline-offset-3">
      <Image src={author.image} width={size} height={size} alt="" className="shrink-0 rounded-full ring-1 ring-edge" />
      <span>
        {detailed && <span className="block text-[13px] font-normal text-muted">Written by</span>}
        {name}
        {detailed && <span className="block text-[13px] font-normal text-muted">{author.jobTitle}</span>}
      </span>
    </a>
  );
}

const dates = new Intl.DateTimeFormat("en-US", { month: "short", day: "numeric", year: "numeric", timeZone: "UTC" });

export function GuideDate({ date }: { date: string }) {
  return <time dateTime={date}>{dates.format(new Date(date))}</time>;
}

type CardProps = { post: Post; heading?: "h2" | "h3" };

export function GuideCard({ post, heading: Heading = "h2" }: CardProps) {
  const Icon = icons[post.cover];

  return (
    <article className="relative flex min-w-0 flex-col items-start">
      <GuideCover cover={post.cover} className="aspect-[1.69] w-full rounded-2xl" />
      <div className="mt-4 flex flex-wrap items-center gap-2 text-[13px] text-muted">
        <span className="flex items-center gap-1.5 font-medium text-accent"><Icon size={15} aria-hidden />{post.category}</span>
        <span aria-hidden>·</span>
        <GuideDate date={post.publishedAt} />
      </div>
      <Heading className="mt-2 text-[23px] leading-[1.2] font-[550] tracking-[-0.036em] text-balance">
        <a className="after:absolute after:inset-0 hover:text-accent" href={`/blog/${post.slug}`}>{post.title}</a>
      </Heading>
      <p className="mt-3 mb-4 text-[15px] leading-relaxed text-pretty text-muted">{post.description}</p>
      <div className="mt-auto text-sm"><Byline name={post.author} /></div>
    </article>
  );
}

export function FeaturedGuide({ post }: CardProps) {
  return (
    <article className="relative mt-11 mb-[54px] grid grid-cols-[1.26fr_1fr] items-center gap-[clamp(30px,4vw,56px)] nav-compact:mt-8 nav-compact:mb-10 nav-compact:grid-cols-2 nav-compact:gap-6 single:mt-7 single:mb-8 single:grid-cols-1">
      <GuideCover cover={post.cover} className="aspect-[1.65] rounded-[22px] nav-compact:aspect-[1.3] single:aspect-[1.62] single:rounded-2xl" />
      <div>
        <p className="eyebrow flex items-center gap-2 text-accent"><BookOpen size={16} aria-hidden /> Featured guide</p>
        <h2 className="mt-4 mb-3.5 text-[clamp(31px,2.9vw,39px)] leading-[1.09] font-[550] tracking-[-0.048em] text-balance phone:text-[29px]">
          <a className="after:absolute after:inset-0 hover:text-accent" href={`/blog/${post.slug}`}>{post.title}</a>
        </h2>
        <p className="text-[17px] leading-[1.55] text-pretty text-muted compact:text-base">{post.description}</p>
        <div className="mt-6 flex flex-wrap items-center gap-2.5 text-sm text-muted compact:mt-4">
          <Byline name={post.author} />
          <span aria-hidden>·</span>
          <GuideDate date={post.publishedAt} />
        </div>
        <span aria-hidden className="mt-6 inline-flex items-center gap-2 text-[15px] font-[540] text-accent compact:mt-4">
          Read guide <ArrowRight size={17} />
        </span>
      </div>
    </article>
  );
}
