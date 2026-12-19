import { Breadcrumbs } from "@/components/Breadcrumbs";
import { EditorialSchema } from "@/components/EditorialSchema";
import { GuideListing } from "@/components/GuideListing";
import { getPosts } from "@/lib/blog";
import { blogPage, editorialMetadata } from "@/lib/editorial";

export const metadata = editorialMetadata(blogPage);

export default function BlogPage() {
  const posts = getPosts();
  return (
    <main id="top" className="editorial-wrap">
      <EditorialSchema page={blogPage} posts={posts} />
      <Breadcrumbs />
      <h1 className="editorial-title">Mac capture guides</h1>
      <p className="mt-3.5 text-[19px] leading-normal text-pretty text-muted phone:text-[17px]">
        Practical tips for screenshots and screen recordings with Open Screen Shot.
      </p>
      <GuideListing posts={posts} />
    </main>
  );
}
