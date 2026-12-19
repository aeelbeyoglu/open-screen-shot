import { notFound } from "next/navigation";
import { Breadcrumbs } from "@/components/Breadcrumbs";
import { EditorialSchema } from "@/components/EditorialSchema";
import { Byline, GuideCard, GuideDate } from "@/components/GuideCard";
import { GuideCover } from "@/components/GuideCover";
import { GuideTools } from "@/components/GuideTools";
import { siteUrl } from "@/data/site";
import { getArticle, getPosts, getPostSource } from "@/lib/blog";
import { articlePage, editorialMetadata } from "@/lib/editorial";
import styles from "./article.module.css";

type Props = { params: Promise<{ slug: string }> };

export function generateStaticParams() {
  return getPosts().map(({ slug }) => ({ slug }));
}

export async function generateMetadata({ params }: Props) {
  const { slug } = await params;
  const post = getPostSource(slug)?.post;
  if (!post) notFound();
  return editorialMetadata(articlePage(post));
}

export default async function GuidePage({ params }: Props) {
  const { slug } = await params;
  const article = getArticle(slug);
  if (!article) notFound();
  const { post, body, intro, minutes, sections } = article;
  const page = articlePage(post);
  const related = getPosts().filter(item => item.slug !== slug).slice(0, 3);
  return (
    <main id="top" className="editorial-wrap">
      <EditorialSchema page={page} />
      <article>
        <Breadcrumbs title={post.title} />
        <h1 className="editorial-title max-w-[850px] text-[clamp(38px,4.6vw,59px)] phone:text-[clamp(33px,9.3vw,42px)]">
          {post.title}
        </h1>
        <p className={styles.intro} dangerouslySetInnerHTML={{ __html: intro }} />
        <div className="flex flex-wrap items-center gap-x-3 gap-y-2 text-sm text-muted phone:gap-x-2">
          <span className="hidden nav-compact:inline-flex phone:basis-full"><Byline name={post.author} /></span>
          <span aria-hidden className="hidden nav-compact:inline phone:hidden">·</span>
          <GuideDate date={post.publishedAt} />
          {post.updatedAt && post.updatedAt !== post.publishedAt && (
            <span>Updated <GuideDate date={post.updatedAt} /></span>
          )}
          <span aria-hidden>·</span>
          {minutes} min read
        </div>
        <div className="mt-10 grid grid-cols-[minmax(0,2.65fr)_minmax(226px,1fr)] items-start gap-[clamp(35px,5vw,74px)] nav-compact:mt-6 nav-compact:grid-cols-1 nav-compact:gap-5">
          <div className="min-w-0">
            <GuideCover cover={post.cover} className="mb-10 aspect-[1.95] rounded-[22px] phone:mb-8 phone:aspect-[1.62] phone:rounded-2xl" />
            <div className={styles.prose} dangerouslySetInnerHTML={{ __html: body }} />
          </div>
          <aside className="sticky top-28 text-sm nav-compact:static nav-compact:row-start-1">
            <div className="nav-compact:hidden"><Byline name={post.author} detailed /></div>
            <GuideTools sections={sections} url={siteUrl + page.path} />
          </aside>
        </div>
      </article>
      {related.length > 0 && (
        <section className="mt-16 border-t border-edge pt-10" aria-labelledby="related">
          <h2 className="mb-6 text-[32px] leading-tight font-[550] tracking-[-0.048em]" id="related">More Mac guides</h2>
          <div className="grid grid-cols-3 gap-x-6 gap-y-10 nav-compact:grid-cols-2 single:grid-cols-1">
            {related.map(item => <GuideCard key={item.slug} post={item} heading="h3" />)}
          </div>
        </section>
      )}
    </main>
  );
}
