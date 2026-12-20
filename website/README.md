# Open Screen Shot website

[Visit the site](https://open-screen-shot.com/)

This static Next.js site is independent of the Mac app. Its interactive examples use a sample landscape. The website never requests screen, camera or microphone access. It follows the system theme until the visitor chooses a theme, which is saved locally.

The [Privacy Policy](src/app/privacy/page.tsx) and [Terms of Use](src/app/terms/page.tsx) share the site's navigation and footer. Publisher details come from [src/data/site.ts](src/data/site.ts). The homepage links the Organization, WebSite and SoftwareApplication in [JSON-LD](src/components/SiteSchema.tsx).

The [root layout](src/app/layout.tsx) loads TinyAnalytics site 325 once per page in production builds. Cloudflare adds its Web Analytics script on the custom domain. Keep the [privacy notice](src/app/privacy/page.tsx) in sync with both services.

The header walkthrough animates an area capture, annotation and copy using the Web Animations API. The recording example plays a sample slide deck, and the train ticket uses a prefilled booking code. The two text examples write to the clipboard only when a visitor presses Copy or Copy text.

## Development

Use Node.js 24 and npm. From the repository root, run

```sh
cd website
npm ci
npm run dev
```

Edit the release version, links, feature descriptions and shortcuts in [src/data/product.ts](src/data/product.ts). The download link targets the Apple silicon DMG in the matching GitHub release. The walkthrough imports the light and dark editor screenshots from [docs/images](../docs/images) in the repository root.

## About and blog

The [About page](src/app/about/page.tsx) introduces the publisher and guide author. Author names in [content/blog](content/blog) resolve to a portrait, profile link and structured data in [src/data/authors.ts](src/data/authors.ts).

To add a guide, copy [an existing post](content/blog/capture-part-of-screen-mac.md) to a new lowercase, hyphenated Markdown filename. The filename becomes the URL under `/blog/`. Keep `title`, `description`, `category`, `author`, `cover` and a quoted `publishedAt` date in YYYY-MM-DD format. Use `updatedAt` for a later revision. Available cover designs are `capture`, `ticket`, `movie` and `private`.

Start with a short paragraph that answers the question in the title. The template supplies the H1 and builds the table of contents from H2 headings. Only use trusted, reviewed Markdown. The build renders the guide, generates a social preview image and adds the URL to the sitemap. The newest post leads the [blog listing](src/app/blog/page.tsx), with filenames breaking ties alphabetically.

## Checks

Run these commands from `website/`.

```sh
npm test
npm run typecheck
npm run build
```

The build produces a static site in `out/`. For a visual check, try both themes and reload, use the menu on a narrow screen, move and resize the selection, switch capture modes, navigate the feature cards, and verify both download links.

Pause and resume the walkthrough, then drag the frame or choose a capture mode to take over. Playback pauses offscreen and while the tab is hidden. With reduced motion enabled, the demo starts in manual mode and plays only on request.

In Screen recording, adjust both ends of the sample clip and play the selection. Reset should restore the full 12 seconds. In Text recognition, edit the booking code and check that Copy uses the edited value. The Privacy link should land above all three cards.

To check keyboard interaction, tab to the demo toolbar and press Left, Right, Home or End. Choose Area and tab past the playback button to the frame. Arrow keys move it, Shift plus an arrow resizes it, and Escape resets it. Switch to another tool and back to check that the selection persists.

## Cloudflare Workers

Use the authenticated Cloudflare `cf` CLI. The scripts were tested with `cf` 0.15.0. [scripts/package-worker.mjs](scripts/package-worker.mjs) packages only the export as static assets for the `open-screen-shot` Worker. The site has no server runtime or secrets.

| Command | Result |
| --- | --- |
| `npm run preview` | Build and publish a preview named `site`. |
| `npm run worker && cf deploy --prebuilt --dry-run` | Build and validate the production package locally. |
| `npm run deploy` | Publish on `open-screen-shot.com` and `www.open-screen-shot.com`. |

The same origin is used for canonical links, structured data, robots.txt and the sitemap. If deploying a fork, update the domain, Worker name and publisher in `src/data/site.ts` before publishing.
