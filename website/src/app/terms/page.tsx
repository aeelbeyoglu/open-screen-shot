import { LegalDocument } from "@/components/LegalDocument";
import { repository } from "@/data/product";
import { publisher } from "@/data/site";

export const metadata = {
  title: "Terms of Use",
  description: "Terms for using the Open Screen Shot website and Mac app, including the free beta, capture permissions and sharing.",
  alternates: { canonical: "/terms" },
};

export default function Terms() {
  return (
    <LegalDocument title="Terms of Use" email={publisher.email} updatedAt="2026-12-17">
      <p>
        {publisher.name} (“we”) publishes Open Screen Shot. These terms apply when you use
        this website or the Mac app, including beta releases.
        Please read them before downloading or using the app. If you disagree, please
        don’t use the website or app.
      </p>

      <h2>Using the beta</h2>
      <p>
        You may download and use the free beta for your own work on Macs you own or
        have permission to use. You can stop at any time by quitting and removing the
        app. Delete any saved files and local history separately if you want to remove them.
      </p>
      <p>
        The app is in development. Features can change, and a recording may fail or
        stop early. Test your audio settings before an important session and save a
        separate copy of anything you need to keep.
      </p>

      <h2>Permission to capture</h2>
      <p>
        Only capture material you have the right to use. Get any permissions required
        to record people, conversations, screens or audio. Respect privacy, copyright,
        confidentiality and the rules that apply to your workplace. Don’t use the app
        for unlawful surveillance or try to bypass security controls on this site.
      </p>
      <p>
        We claim no rights to your captures. You remain responsible for what you
        record and share. Check the final export for personal or confidential details
        before sending it. The <a href="/privacy">Privacy Policy</a> explains how
        history, editable projects and temporary files work.
      </p>

      <h2>Software and third-party services</h2>
      <p>
        We and our licensors retain our rights in the app, website, artwork and branding.
        Any separate license supplied with code or other materials governs those materials.
        Public access to the <a href={repository}>source repository</a> does not by itself
        grant permission to redistribute the app or use our branding.
      </p>
      <p>
        GitHub hosts the source and downloads. When you use GitHub or another linked
        service, its own terms and policies apply.
      </p>

      <h2>Availability and responsibility</h2>
      <p>
        We provide the site and beta as available and can’t guarantee uninterrupted or
        error-free operation. To the extent the law allows, we exclude liability for
        indirect losses arising from their use. These terms preserve your mandatory
        consumer rights and any liability the law does not allow us to exclude.
      </p>

      <h2>Applicable law and updates</h2>
      <p>
        The laws of the Republic of Türkiye govern these terms, subject to any mandatory
        protections and rights to bring claims where you live. If we change the terms,
        we’ll post the revised text here and update the date above. We’ll provide
        additional notice where required.
      </p>

      <h2>Questions about these terms</h2>
      <p>Contact us by email or post using the details below.</p>
    </LegalDocument>
  );
}
