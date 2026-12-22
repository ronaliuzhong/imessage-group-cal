"use client";

import { useState, useSyncExternalStore } from "react";

const noopSubscribe = () => () => {};

// Shows a full URL for this site and copies it for pasting into a group chat.
// The URL is built in the browser (the server doesn't know which address you
// used), so it's right on localhost and on the deployed site alike.
export function CopyLink({ path, label }: { path: string; label: string }) {
  const origin = useSyncExternalStore(noopSubscribe, () => window.location.origin, () => "");
  const url = origin + path;
  const [copied, setCopied] = useState(false);

  async function copy() {
    await navigator.clipboard.writeText(url);
    setCopied(true);
    setTimeout(() => setCopied(false), 2000);
  }

  return (
    <div className="flex w-full max-w-md gap-2">
      <input
        readOnly
        value={url}
        aria-label={label}
        onFocus={(e) => e.target.select()}
        className="min-w-0 flex-1 rounded-lg border border-line bg-muted px-3 py-2 font-mono text-xs text-ink"
      />
      <button
        onClick={copy}
        className="shrink-0 rounded-lg bg-accent px-4 py-2 font-medium text-white hover:opacity-90"
      >
        {copied ? "Copied!" : "Copy link"}
      </button>
    </div>
  );
}
