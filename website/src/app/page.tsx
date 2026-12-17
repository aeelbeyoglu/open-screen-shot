import { Download } from "@/components/Download";
import { FeatureRail } from "@/components/FeatureRail";
import { FeatureSpotlights } from "@/components/FeatureSpotlights";
import { Hero } from "@/components/Hero";
import { Privacy } from "@/components/Privacy";
import { ShortcutList } from "@/components/ShortcutList";
import { SiteSchema } from "@/components/SiteSchema";
import { Walkthrough } from "@/components/Walkthrough";
import { features, shortcuts, steps } from "@/data/product";

export const metadata = { alternates: { canonical: "/" } };

export default function Page() {
  return (
    <>
      <SiteSchema />
      <main id="top" className="pt-2 phone:pt-1.5">
        <Hero />
        <FeatureRail features={features} />
        <FeatureSpotlights />
        <Walkthrough steps={steps} />
        <Privacy />
        <ShortcutList shortcuts={shortcuts} />
        <Download />
      </main>
    </>
  );
}
