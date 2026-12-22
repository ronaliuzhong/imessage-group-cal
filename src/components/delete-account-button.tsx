"use client";

import { useState } from "react";
import { deleteAccount } from "@/app/actions";
import { SubmitButton } from "@/components/submit-button";

// Two steps, since deleting can't be undone.
export function DeleteAccountButton() {
  const [confirming, setConfirming] = useState(false);

  if (!confirming) {
    return (
      <button onClick={() => setConfirming(true)} className="self-start text-sm text-destructive underline hover:opacity-80">
        Delete account
      </button>
    );
  }
  return (
    <form action={deleteAccount} className="flex flex-col gap-2 rounded-lg border border-destructive/40 p-3 text-sm bg-surface">
      <p>
        This deletes your Coucal account: your groups (unless others are still in them), your answers, and
        the Coucal calendar in your Google Calendar. It can&apos;t be undone.
      </p>
      <div className="flex gap-3">
        <SubmitButton pendingLabel="Deleting…" className="rounded-lg border border-destructive bg-surface px-3 py-1.5 font-medium text-destructive hover:bg-destructive-fill">
          Delete my account
        </SubmitButton>
        <button type="button" onClick={() => setConfirming(false)} className="text-secondary underline">
          Cancel
        </button>
      </div>
    </form>
  );
}
