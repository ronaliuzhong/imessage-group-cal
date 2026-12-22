import Link from "next/link";
import { CONTACT_EMAIL } from "@/lib/site";

// On every page: the privacy policy and a way to reach us (Google's review
// and the App Store look for both; the App Store's "Support URL" is the
// homepage).
export function SiteFooter() {
  return (
    <footer className="mx-auto mt-auto flex w-full max-w-6xl flex-wrap justify-center gap-x-4 gap-y-1 px-4 py-6 text-xs text-secondary sm:px-6">
      <span>© Coucal</span>
      <Link href="/privacy" className="hover:text-ink hover:underline">Privacy policy</Link>
      <a href={`mailto:${CONTACT_EMAIL}`} className="hover:text-ink hover:underline">
        Contact: {CONTACT_EMAIL}
      </a>
    </footer>
  );
}
