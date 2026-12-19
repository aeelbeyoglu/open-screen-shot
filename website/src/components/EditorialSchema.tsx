import { getAuthor } from "@/data/authors";
import { productName } from "@/data/product";
import { siteUrl } from "@/data/site";
import type { Post } from "@/lib/blog";
import type { EditorialPage } from "@/lib/editorial";
import { app, organization, SiteSchema, website } from "./SiteSchema";

const blog = { "@id": siteUrl + "/blog#blog" };

function person(name: string) {
  const { url, id, jobTitle, sameAs, image } = getAuthor(name);
  return {
    "@type": "Person", "@id": id, name, url, jobTitle, sameAs,
    image: siteUrl + image,
    worksFor: organization,
  };
}

function posting(post: Post) {
  const url = `${siteUrl}/blog/${post.slug}`;
  return {
    "@type": "BlogPosting", "@id": url + "#article", url,
    headline: post.title, description: post.description, articleSection: post.category,
    datePublished: post.publishedAt, dateModified: post.updatedAt ?? post.publishedAt,
    image: url + "/cover.png",
    author: person(post.author), publisher: organization,
    mainEntityOfPage: { "@id": url + "#page" },
    isPartOf: blog, about: app, inLanguage: "en",
  };
}

export function EditorialSchema({ page, posts, writer }: {
  page: EditorialPage;
  posts?: Post[];
  writer?: string;
}) {
  const { title, path, description, post } = page;
  const url = siteUrl + path;
  const about = path === "/about";
  const trail = [
    ["Home", siteUrl + "/"],
    ...(!about ? [["Blog", siteUrl + "/blog"]] : []),
    ...(about || post ? [[about ? "About" : title, url]] : []),
  ];
  const breadcrumbs = {
    "@type": "BreadcrumbList", "@id": url + "#breadcrumbs",
    itemListElement: trail.map(([name, item], index) => ({ "@type": "ListItem", position: index + 1, name, item })),
  };
  const webPage = {
    "@type": about ? "AboutPage" : post ? "WebPage" : "CollectionPage",
    "@id": url + "#page", name: title, description, url,
    isPartOf: website, publisher: organization, inLanguage: "en",
    about: app, breadcrumb: { "@id": breadcrumbs["@id"] },
    mainEntity: about ? organization : post ? { "@id": url + "#article" } : blog,
    ...(writer && { mentions: person(writer) }),
  };
  const nodes: object[] = [webPage, breadcrumbs];
  if (!about) {
    nodes.push({
      "@type": "Blog", ...blog, name: productName + " blog", url: siteUrl + "/blog",
      publisher: organization, about: app, isPartOf: website, blogPost: posts?.map(posting),
    });
  }
  if (post) nodes.push(posting(post));
  return <SiteSchema nodes={nodes} />;
}
