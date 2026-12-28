"use client";

import { leaveGroup } from "@/app/actions";
import { SubmitButton } from "@/components/submit-button";

// Asks for confirmation first, since leaving the last spot deletes the group.
export function LeaveGroupButton({ groupId, isLastMember }: { groupId: string; isLastMember: boolean }) {
  const message = [
    isLastMember ? "Leave and delete this group? You’re the only member." : "Leave this group?",
    "You’ll stop sharing availability with this group and lose access to its calendar. Coucal will remove your upcoming RSVPs and the corresponding events from your Google Calendar.",
    isLastMember ? "Deleting the group is permanent." : "Rejoining won’t restore those RSVPs.",
  ].join("\n\n");

  return (
    <form
      action={leaveGroup.bind(null, groupId)}
      onSubmit={(e) => {
        if (!window.confirm(message)) e.preventDefault();
      }}
    >
      <SubmitButton
        pendingLabel="Leaving…"
        className="text-sm text-destructive underline hover:opacity-80"
      >
        {isLastMember ? "Leave and delete group" : "Leave group"}
      </SubmitButton>
    </form>
  );
}
