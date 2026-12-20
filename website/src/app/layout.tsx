import type { Metadata } from "next";
import localFont from "next/font/local";
import { Footer } from "@/components/Footer";
import { Header } from "@/components/Header";
import { productName } from "@/data/product";
import { publisher, siteUrl } from "@/data/site";
import "./globals.css";

const geist = localFont({
  src: "../../node_modules/@fontsource-variable/geist/files/geist-latin-wght-normal.woff2",
  display: "swap",
  variable: "--font-geist",
  weight: "100 900",
});

export const metadata: Metadata = {
  metadataBase: new URL(siteUrl),
  title: {
    default: `${productName} — Screenshots and recording for Mac`,
    template: `%s — ${productName}`,
  },
  applicationName: productName,
  publisher: publisher.name,
  description:
    "Capture screenshots, annotate images, recognize text and record your screen from the macOS menu bar. Your captures stay on your Mac.",
  icons: { icon: "/images/icon.png", apple: "/images/icon.png" },
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={geist.variable} suppressHydrationWarning>
      <head>
        <script src="/theme.js" />
        {process.env.NODE_ENV === "production" && (
          <script src="https://dash.tinyanalytics.io/script.js?siteId=325" defer />
        )}
      </head>
      <body>
        <Header />
        {children}
        <Footer />
      </body>
    </html>
  );
}
