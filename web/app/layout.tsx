import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "ResoDeck — make room for what matters",
  description: "A gentler place to keep your habits, spending, and focus in view.",
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
