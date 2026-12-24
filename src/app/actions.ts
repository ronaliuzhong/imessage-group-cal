"use server";

// Server Actions: functions the browser can trigger (usually from a <form>),
// but which run on the server. Next.js exposes each one as an endpoint that
// anyone could call directly, so every action checks who's signed in itself
// rather than trusting the page it came from.

import { revalidatePath } from "next/cache";
import { notFound, redirect } from "next/navigation";
import { signIn, signOut } from "@/auth";
import { removeUserFromPlan, syncPlanForUser } from "@/lib/calendar-sync";
import { normalizeColor } from "@/lib/colors";
import { prisma } from "@/lib/db";
import { deleteAccountFor } from "@/lib/account";
import { createGroupFor, joinGroupFor } from "@/lib/groups";
import { createPlanFor, setPlanColorFor, setRsvpFor } from "@/lib/plan-writes";
import { cancelPlanFor, undoCancelFor } from "@/lib/plan-cancellation";
import { updatePlanFor, type EditScope } from "@/lib/plan-edits";
import type { PlanInput } from "@/lib/plan-input";
import { requireUser } from "@/lib/session";

export async function signInWithGoogle(redirectTo: string) {
  await signIn("google", { redirectTo });
}

export async function signOutAction() {
  await signOut({ redirectTo: "/" });
}

// Deletes the signed-in person's account (see src/lib/account.ts). Their
// session goes with it, so the home page shows the signed-out screen.
export async function deleteAccount() {
  const user = await requireUser();
  await deleteAccountFor(user.id);
  redirect("/?deleted=1");
}

// ---------------------------------------------------------------------------
// Groups
// ---------------------------------------------------------------------------

export async function createGroup(formData: FormData) {
  const user = await requireUser();
  const group = await createGroupFor(
    user.id,
    String(formData.get("name") ?? ""),
    String(formData.get("color") ?? ""),
  );
  if (!group) return;
  redirect(`/groups/${group.id}`);
}

export async function joinGroup(inviteCode: string) {
  const user = await requireUser();
  const group = await joinGroupFor(user.id, inviteCode);
  if (!group) notFound();
  redirect(`/groups/${group.id}`);
}

// Plans in a group that still have something coming up (or never end).
const upcomingIn = (groupId: string) => ({
  groupId,
  OR: [{ seriesEnd: null }, { seriesEnd: { gt: new Date() } }],
});

export async function leaveGroup(groupId: string) {
  const user = await requireUser();
  // Leaving means you're out of this group's upcoming plans too: take them off
  // your calendar and drop your answers. (Past plans are left alone.)
  const plans = await prisma.plan.findMany({ where: upcomingIn(groupId), select: { id: true } });
  for (const plan of plans) await removeUserFromPlan(plan.id, user.id);

  // deleteMany (rather than delete) doesn't error if they already left,
  // e.g. from another tab.
  await prisma.groupMember.deleteMany({ where: { groupId, userId: user.id } });
  // Last one out deletes the group. These two steps deliberately aren't
  // wrapped in a transaction: each commits on its own, so if the last two
  // members leave at the same moment, whichever runs second sees nobody left.
  await prisma.group.deleteMany({ where: { id: groupId, members: { none: {} } } });
  redirect("/");
}

// Sets the color *you* see a group in (a preset or a custom "#rrggbb"), and
// recolors that group's plans on your Google Calendar. Nobody else's changes.
export async function setMyGroupColor(groupId: string, value: string) {
  const user = await requireUser();
  const updated = await prisma.groupMember.updateMany({
    where: { groupId, userId: user.id },
    data: { color: normalizeColor(value) }, // anything unrecognized becomes the default
  });
  if (updated.count === 0) return; // not a member

  const plans = await prisma.plan.findMany({ where: upcomingIn(groupId), select: { id: true } });
  await Promise.all(plans.map((plan) => syncPlanForUser(plan.id, user.id)));
  revalidatePath("/", "layout");
}

// Your own color for one plan (null = back to your group color).
export async function setMyPlanColor(planId: string, value: string | null) {
  const user = await requireUser();
  if (await setPlanColorFor(user.id, planId, value)) revalidatePath("/", "layout");
}

export async function setCalendarIncluded(calendarId: string, included: boolean) {
  const user = await requireUser();
  if (typeof calendarId !== "string" || calendarId.length > 1024 || typeof included !== "boolean") {
    throw new Error("Invalid calendar setting");
  }
  // Only calendars that appear in the user's own Google calendar list are ever
  // queried, so saving a preference for some other ID would have no effect.
  await prisma.calendarPreference.upsert({
    where: { userId_calendarId: { userId: user.id, calendarId } },
    create: { userId: user.id, calendarId, included },
    update: { included },
  });
  // Re-render every page so calendars (home and groups) reflect the change.
  revalidatePath("/", "layout");
}

// ---------------------------------------------------------------------------
// Plans
//
// Problems are returned (not thrown) from actions the forms call directly:
// in production Next.js hides thrown error messages from the browser, so a
// thrown "Give the plan a name" would never be seen.
// ---------------------------------------------------------------------------

export type { EditScope } from "@/lib/plan-edits";

export async function createPlan(
  groupId: string,
  input: PlanInput,
): Promise<{ shareCode: string } | { error: string }> {
  const user = await requireUser();
  const result = await createPlanFor(user.id, groupId, input);
  if ("error" in result) return { error: result.error };
  revalidatePath(`/groups/${groupId}`);
  return { shareCode: result.plan.shareCode };
}

// Edits a plan (see updatePlanFor in src/lib/plan-edits.ts), then refreshes
// the pages that show it.
export async function updatePlan(
  planId: string,
  input: PlanInput,
  scope: EditScope = "all",
  occurrence?: string | null,
): Promise<{ shareCode: string } | { error: string }> {
  const user = await requireUser();
  const result = await updatePlanFor(user.id, planId, input, scope, occurrence);
  if ("shareCode" in result) revalidatePath("/", "layout");
  return result;
}

export async function cancelPlan(planId: string, scope: EditScope = "all", occurrence?: string | null) {
  const user = await requireUser();
  const result = await cancelPlanFor(user.id, planId, scope, occurrence);
  if ("error" in result) return result;
  revalidatePath("/", "layout");
  redirect(`/groups/${result.groupId}?undo=${result.undoId}`);
}

export async function undoCancel(undoId: string) {
  const user = await requireUser();
  const result = await undoCancelFor(user.id, undoId);
  if ("ok" in result) revalidatePath("/", "layout");
  return result;
}

// Anyone signed in who has the plan link can RSVP, matching who can view it.
// For repeating plans, `occurrence` is the date being answered ("just this
// one"); leaving it out answers every date ("all of them"), replacing any
// per-date answers. Their Google Calendar is updated to match.
export async function setRsvp(planId: string, response: "GOING" | "NOT_GOING", occurrence?: string | null) {
  const user = await requireUser();
  if (response !== "GOING" && response !== "NOT_GOING") throw new Error("Invalid RSVP");
  if (!(await setRsvpFor(user.id, planId, response, occurrence))) return false;
  revalidatePath("/", "layout");
  return true;
}
