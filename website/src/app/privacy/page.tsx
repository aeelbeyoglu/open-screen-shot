import { LegalDocument } from "@/components/LegalDocument";
import { publisher } from "@/data/site";

export const metadata = {
  title: "Privacy Policy",
  description: "How Open Screen Shot handles captures, recording permissions and local history, and what happens when you visit the site or contact us.",
  alternates: { canonical: "/privacy" },
};

export default function PrivacyPolicy() {
  return (
    <LegalDocument title="Privacy Policy" email={publisher.privacyEmail} updatedAt="2026-12-20">
      <p>
        <strong>Open Screen Shot processes screenshots and recordings on your Mac.</strong>{" "}
        The app needs no account, sends us no usage analytics and does not upload
        your captures.
      </p>
      <p>
        {publisher.name} (“we”) publishes the app and is the data controller for
        personal data we receive through this website or when you contact us.
      </p>

      <h2>What the app can access</h2>
      <p>
        macOS asks for permission to capture your screen. You can choose to record
        computer audio and enable the microphone for narration. Recording a window
        can include sound from other windows of the same app. You can review or
        revoke these permissions in System Settings under Privacy &amp; Security.
      </p>
      <p>
        Editing, text recognition and QR code detection run on your Mac. Saving to
        a synced folder, copying to a shared clipboard or sending a file to another
        app can make it available on other devices or to other people.
      </p>

      <h2>History and private captures</h2>
      <p>
        By default, local history keeps captures for 24 hours with a soft limit of
        2 GB. In Settings you can turn history off or choose 24 hours, 7 days or
        30 days. You can also remove individual items from Capture History. Settings
        are stored locally. After an interruption, recording segments may remain on
        disk so the app can recover them on a later launch.
      </p>
      <p>
        Private captures skip history, automatic copying and automatic saving.
        Private screenshots stay in memory until you act on them. Private recordings
        and temporary exports use temporary files on disk. The app clears these
        files on a normal quit and at the next launch.
      </p>
      <p>
        <strong>Deleting history leaves exported files and clipboard copies intact.</strong>{" "}
        Editable projects keep the original image, including pixels behind covers.
        To hide a detail, cover it and share a flattened PNG or JPEG after checking the result.
      </p>

      <h2>When you visit the website</h2>
      <p>
        The demos use sample content and don’t access your screen, camera or microphone.
        Edits to the sample ticket stay in your browser. The text demos write to your
        clipboard only when you press a copy button. Choosing a theme saves that
        preference in local storage until you change it or clear site data.
      </p>
      <p>
        <a href="https://www.cloudflare.com/privacypolicy/">Cloudflare</a> hosts and
        protects the site. It automatically processes request information such as your
        IP address, browser details, requested URL and time of access to deliver pages
        and detect abuse.
      </p>
      <p>
        A <a href="https://developers.cloudflare.com/web-analytics/data-metrics/data-origin-and-collection/">Cloudflare Web Analytics</a>{" "}
        script measures visits and page load times so we can spot performance problems.
        Reports can include the page path, referring site, country, browser and device
        type.
      </p>
      <p>
        We use <a href="https://tinyanalytics.io/">TinyAnalytics</a> to see which pages
        people visit and how they use the site. It stores a visitor ID in your browser’s
        local storage. It can record page URLs, referring sites, button clicks, downloads,
        scrolling and excerpts of page text you select and copy.
      </p>
      <p>
        Both analytics tools run only on this website. We don’t use advertising trackers
        or sell personal data.
      </p>
      <p>
        If you download the app or visit the repository, GitHub receives your request
        under its <a href="https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement">privacy statement</a>.
      </p>

      <h2>Messages, retention and sharing</h2>
      <p>
        If you email us, we use your address, message and any attachments to answer
        your request. Please remove sensitive details before sending examples. Public
        GitHub issues can be read by anyone.
      </p>
      <p>
        We keep correspondence and technical records only as long as needed to
        resolve requests, protect the site or meet legal duties. Hosting and email
        providers process information for these purposes and may operate outside
        Türkiye. International transfers are subject to applicable data protection
        requirements. We may disclose information to authorities when required by law.
      </p>

      <h2>Legal grounds and your rights</h2>
      <p>
        Under Türkiye’s <a href="https://www.kvkk.gov.tr/Icerik/6649/Personal-Data-Protection-Law">Personal Data Protection Law No. 6698</a>{" "}
        (KVKK), we rely on our legitimate interests in securing the site, monitoring
        performance and answering inquiries where those interests respect your
        fundamental rights.
        We also process data as necessary to meet legal obligations or perform a
        contract with you.
      </p>
      <p>
        Under Article 11, you can ask whether we process your data, why, how we use
        it and who receives it in Türkiye or abroad. You may request correction or,
        where the law allows, deletion or destruction, and ask us to notify recipients.
        You may object to an adverse result based solely on automated analysis and
        seek compensation for damage from unlawful processing.
      </p>
      <p>
        Contact us by email or post to exercise your rights. We may need to verify
        your identity before responding. We can’t retrieve or delete files that
        exist only on your Mac. We’ll publish policy changes here with a revised date.
      </p>
    </LegalDocument>
  );
}
