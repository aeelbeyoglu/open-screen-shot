import type { MetadataRoute } from "next";
import { siteUrl } from "@/data/site";
import { getPosts } from "@/lib/blog";

export const dynamic = "force-static";

export default function sitemap(): MetadataRoute.Sitemap {
  return [
    ...["/", "/about", "/blog", "/privacy", "/terms"].map(path => ({ url: siteUrl + path })),
    ...getPosts().map(post => ({
      url: `${siteUrl}/blog/${post.slug}`,
      lastModified: post.updatedAt ?? post.publishedAt,
    })),
  ];
}
