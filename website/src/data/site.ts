// The static export and the Cloudflare package must agree on one public origin.
export const workerName = "open-screen-shot";
export const domain = "open-screen-shot.com";
export const siteUrl = `https://${domain}`;

export const publisher = {
  name: "Next Yazılım Teknoloji Anonim Şirketi",
  url: "https://nextyazilimteknoloji.com.tr",
  street: "Üniversiteler Mahallesi 1606. Cadde 4A Blok No:304",
  city: "Ankara",
  mersis: "0631159834400001",
  email: "info@nextyazilimteknoloji.com.tr",
  privacyEmail: "kvkk@nextyazilimteknoloji.com.tr",
} as const;
