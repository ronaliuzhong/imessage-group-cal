import { headers } from "next/headers";
import { Bird } from "@/components/logo";
import { appStoreListing } from "@/lib/app-store";

export async function IPhonePrompt() {
  const agent = (await headers()).get("user-agent");
  if (!agent?.includes("iPhone")) return null;

  const listing = appStoreListing(process.env.COUCAL_APP_STORE_URL);
  return (
    <aside className="flex items-start gap-3 rounded-xl border border-line bg-surface p-4">
      <Bird className="mt-1 h-4 w-auto shrink-0 text-accent" />
      <div className="flex flex-col items-start gap-1">
        <h2 className="font-medium">Coucal in iMessage</h2>
        <p className="text-sm text-secondary">
          {listing
            ? "Find a time and make plans right in your group chat. You can also keep using the web."
            : "The iPhone app is in testing. You can use Coucal here without installing anything."}
        </p>
        {listing && (
          <a href={listing} className="mt-2 rounded-lg bg-ink px-4 py-2 text-sm font-medium text-white hover:opacity-90">
            Download on the App Store
          </a>
        )}
      </div>
    </aside>
  );
}
