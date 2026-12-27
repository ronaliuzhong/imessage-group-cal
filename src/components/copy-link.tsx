"use client";

import { useEffect, useRef, useState, useSyncExternalStore } from "react";

const noopSubscribe = () => () => {};

// The origin comes from the browser, so links work on localhost as well as
// the deployed site. Only plan links offer the system share sheet.
export function CopyLink({ path, label, shareTitle }: { path: string; label: string; shareTitle?: string }) {
  const origin = useSyncExternalStore(noopSubscribe, () => window.location.origin, () => "");
  const url = origin + path;
  const canShare = useSyncExternalStore(noopSubscribe, () => typeof navigator.share === "function", () => false);
  const input = useRef<HTMLInputElement>(null);
  const [status, setStatus] = useState("");

  useEffect(() => {
    if (!status) return;
    const timer = setTimeout(() => setStatus(""), 4000);
    return () => clearTimeout(timer);
  }, [status]);

  async function copy() {
    try {
      await navigator.clipboard.writeText(url);
      setStatus("Link copied.");
    } catch {
      input.current?.focus();
      input.current?.select();
      setStatus("Select and copy the link manually.");
    }
  }

  async function share() {
    setStatus("");
    try {
      // Keep the call inside the click handler. Creating a plan alone must
      // never open a share sheet or write to the clipboard.
      await navigator.share({ title: shareTitle, url });
    } catch (error) {
      if (error instanceof Error && error.name === "AbortError") return;
      setStatus("Couldn’t open sharing. Use Copy link instead.");
    }
  }

  const showShare = canShare && shareTitle !== undefined;
  return (
    <div className="flex w-full max-w-md flex-col gap-2">
      <div className="flex flex-wrap gap-2">
        {showShare && (
          <button
            type="button"
            onClick={share}
            className="flex flex-1 items-center justify-center gap-2 rounded-lg bg-accent px-3 py-2 font-medium text-white hover:opacity-90"
          >
            <svg
              aria-hidden="true" viewBox="0 0 24 24" className="size-5" fill="none"
              stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round"
            >
              <path d="M12 15V2m-4 4 4-4 4 4M7 9H4v12h16V9h-3" />
            </svg>
            Share plan
          </button>
        )}
        <input
          ref={input}
          readOnly
          value={url}
          aria-label={label}
          onFocus={(e) => e.target.select()}
          className={`min-w-0 rounded-lg border border-line bg-muted px-3 py-2 font-mono text-xs text-ink ${showShare ? "order-last w-full" : "flex-1"}`}
        />
        <button
          type="button"
          onClick={copy}
          className={`shrink-0 rounded-lg px-4 py-2 font-medium hover:opacity-90 ${showShare ? "border border-line bg-surface" : "bg-accent text-white"}`}
        >
          Copy link
        </button>
      </div>
      <span role="status" className="text-sm text-secondary empty:hidden">{status}</span>
    </div>
  );
}
