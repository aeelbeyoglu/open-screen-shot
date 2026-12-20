import type { ReactNode } from "react";
import { publisher } from "@/data/site";

interface LegalDocumentProps {
  title: string;
  email: string;
  updatedAt: string;
  children: ReactNode;
}

export function LegalDocument({ title, email, updatedAt, children }: LegalDocumentProps) {
  const date = new Date(updatedAt).toLocaleDateString("en-US", { dateStyle: "long", timeZone: "UTC" });
  return (
    <main id="top" className="mx-auto max-w-[740px] px-6 pt-40 pb-20 compact:pt-32 phone:px-5 phone:pt-28 phone:pb-12">
      <article className="legal-document">
        <p className="eyebrow">Updated <time dateTime={updatedAt}>{date}</time></p>
        <h1 className="section-heading mt-4 mb-7 text-ink">{title}</h1>
        {children}
        <address className="mt-10 border-t border-edge pt-7 not-italic">
          <a href={publisher.url}>{publisher.name}</a><br />
          {publisher.street}, {publisher.city}, Türkiye<br />
          MERSİS {publisher.mersis}<br />
          <a href={`mailto:${email}`}>{email}</a>
        </address>
      </article>
    </main>
  );
}
