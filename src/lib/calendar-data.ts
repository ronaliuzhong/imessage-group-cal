import { CalendarNotConnectedError, getBusyBlocks, type BusyBlock } from "@/lib/google";

// Everything the calendar component needs about one person. `busy` is null
// when we couldn't read their calendar (not connected, or access expired).
export type CalendarMember = { id: string; name: string; busy: BusyBlock[] | null };

// Fetches everyone's busy blocks in parallel. One person's broken connection
// shouldn't break the page for the whole group, so failures become busy: null.
export async function loadMembersBusy(
  users: { id: string; name: string | null; email: string }[],
  timeMin: Date,
  timeMax: Date,
): Promise<CalendarMember[]> {
  const results = await Promise.allSettled(
    users.map((user) => getBusyBlocks(user.id, timeMin, timeMax)),
  );
  return users.map((user, i) => {
    const result = results[i];
    if (result.status === "rejected" && !(result.reason instanceof CalendarNotConnectedError)) {
      console.error(`Couldn't load calendar for user ${user.id}:`, result.reason);
    }
    return {
      id: user.id,
      name: user.name ?? user.email,
      busy: result.status === "fulfilled" ? result.value : null,
    };
  });
}
