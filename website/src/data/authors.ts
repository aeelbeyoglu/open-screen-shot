// Match each byline to the publisher's English profile and language-independent Person ID.
export const authors = {
  "Fatih İnci": {
    url: "https://nextyazilimteknoloji.com.tr/en/team/fatih-inci",
    id: "https://nextyazilimteknoloji.com.tr/#person-fatih-inci",
    jobTitle: "Full Stack Software Engineer",
    image: "/images/fatih-inci.webp",
    sameAs: ["https://www.linkedin.com/in/fatih-inci/", "https://github.com/fatih-inci"],
  },
} as const;

export function getAuthor(name: string) {
  if (!Object.hasOwn(authors, name)) throw new Error(`Missing profile for ${name}`);
  return { name, ...authors[name as keyof typeof authors] };
}
