import { downloadUrl, productName, version } from "@/data/product";
import { publisher, siteUrl } from "@/data/site";

// Match the publisher's own entity ID across its corporate and product sites.
const organization = { "@id": `${publisher.url}/#organization` };

const schema = {
  "@context": "https://schema.org",
  "@graph": [
    {
      "@type": "Organization",
      ...organization,
      name: publisher.name,
      legalName: publisher.name,
      description: "A software development and research company based in Ankara, Türkiye.",
      url: publisher.url,
      logo: `${publisher.url}/icon.svg`,
      email: publisher.email,
      identifier: { "@type": "PropertyValue", propertyID: "MERSİS", value: publisher.mersis },
      address: {
        "@type": "PostalAddress",
        streetAddress: publisher.street,
        addressLocality: publisher.city,
        addressCountry: "TR",
      },
      sameAs: [
        "https://www.cyberpark.com.tr/next-yazilim-teknoloji-anonim-sirketi-firmasi-1410",
        "https://www.kariyer.net/firma-profil/next-yazilim-teknoloji-anonim-sirketi-314199-361591",
      ],
    },
    {
      "@type": "WebSite",
      "@id": `${siteUrl}/#website`,
      name: productName,
      url: `${siteUrl}/`,
      publisher: organization,
      about: { "@id": `${siteUrl}/#app` },
      inLanguage: "en",
    },
    {
      "@type": "SoftwareApplication",
      "@id": `${siteUrl}/#app`,
      name: productName,
      url: `${siteUrl}/`,
      image: `${siteUrl}/images/icon.png`,
      applicationCategory: "UtilitiesApplication",
      operatingSystem: "macOS 15 or later",
      processorRequirements: "Apple silicon",
      softwareVersion: version,
      isAccessibleForFree: true,
      offers: { "@type": "Offer", price: 0, priceCurrency: "USD", url: `${siteUrl}/#install` },
      publisher: organization,
      downloadUrl,
    },
  ],
};

export function SiteSchema() {
  return (
    <script
      type="application/ld+json"
      dangerouslySetInnerHTML={{ __html: JSON.stringify(schema).replace(/</g, "\\u003c") }}
    />
  );
}
