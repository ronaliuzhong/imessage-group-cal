import type { Prisma } from "@/generated/prisma/client";
import { editablePlan, type EditablePlan } from "@/lib/plans";
import { deleteDetachedEvents, syncPlanForEveryone } from "@/lib/calendar-sync";
import { prisma } from "@/lib/db";
import { dropStaleDates, endPlanBefore } from "@/lib/plan-edits";
import { resolvePlanScope, type EditScope } from "@/lib/plan-scope";

// How long after cancelling "Undo" still works. The button only shows for 5
// seconds; the extra time allows for a slow connection.
const UNDO_WINDOW_MS = 2 * 60_000;

type SavedException = {
  originalStart: string;
  cancelled: boolean;
  title: string | null;
  location: string | null;
  notes: string | null;
  start: string | null;
  end: string | null;
};

// What a cancellation changed, saved so it can be undone.
export type CancelSnapshot =
  | { scope: "all" }
  | { scope: "this"; originalStart: string; previous: SavedException | null }
  | {
      scope: "following";
      originalStart: string;
      repeatUntil: string | null;
      repeatCount: number | null;
      seriesEnd: string | null;
      exceptions: SavedException[];
      dateRsvps: { userId: string; originalStart: string; response: "GOING" | "NOT_GOING" }[];
    };

const saveException = (e: EditablePlan["exceptions"][number]): SavedException => ({
  originalStart: e.originalStart.toISOString(),
  cancelled: e.cancelled,
  title: e.title,
  location: e.location,
  notes: e.notes,
  start: e.start?.toISOString() ?? null,
  end: e.end?.toISOString() ?? null,
});

const restoreException = (planId: string, e: SavedException) => ({
  planId,
  originalStart: new Date(e.originalStart),
  cancelled: e.cancelled,
  title: e.title,
  location: e.location,
  notes: e.notes,
  start: e.start ? new Date(e.start) : null,
  end: e.end ? new Date(e.end) : null,
});

// Cancels a plan, or for repeating plans just this date / this date and
// every later one. Takes it off everyone's Google Calendar. Any member can.
export async function cancelPlanFor(userId: string, planId: string, scope: EditScope = "all", occurrence?: string | null): Promise<
  { error: string } | { groupId: string; undoId: string; expiresAt: Date }
> {
  const result = await prisma.$transaction(async (tx) => {
    const plan = await editablePlan({ id: planId }, userId, tx);
    if (!plan) return { error: "This plan can't be cancelled." };
    // A concurrent departure must either revoke this receipt or prevent its creation.
    const membership = await tx.$queryRaw<{ userId: string }[]>`
      SELECT "userId" FROM "GroupMember"
      WHERE "groupId" = ${plan.groupId} AND "userId" = ${userId} FOR KEY SHARE`;
    if (!membership.length) return { error: "This plan can't be cancelled." };
    const target = resolvePlanScope(plan, scope, occurrence);
    if ("error" in target) return target;

    let dropped: { userId: string; googleEventId: string | null }[] = [];
    let snapshot: CancelSnapshot;
    if (target.scope === "all") {
      snapshot = { scope: "all" };
      await tx.plan.update({ where: { id: plan.id }, data: { cancelledAt: new Date() } });
    } else if (target.scope === "this") {
      const { originalStart } = target;
      const previous = plan.exceptions.find((e) => e.originalStart.getTime() === originalStart.getTime());
      snapshot = {
        scope: "this",
        originalStart: originalStart.toISOString(),
        previous: previous ? saveException(previous) : null,
      };
      await tx.planException.upsert({
        where: { planId_originalStart: { planId: plan.id, originalStart } },
        create: { planId: plan.id, originalStart, cancelled: true },
        update: { cancelled: true },
      });
    } else {
      const { originalStart } = target;
      // "This and following" also removes per-date changes and answers from
      // this date on, so save those too.
      const dateRsvps = await tx.occurrenceRsvp.findMany({
        where: { planId: plan.id, originalStart: { gte: originalStart } },
      });
      snapshot = {
        scope: "following",
        originalStart: originalStart.toISOString(),
        repeatUntil: plan.repeatUntil,
        repeatCount: plan.repeatCount,
        seriesEnd: plan.seriesEnd?.toISOString() ?? null,
        exceptions: plan.exceptions.filter((e) => e.originalStart >= originalStart).map(saveException),
        dateRsvps: dateRsvps.map((r) => ({
          userId: r.userId,
          originalStart: r.originalStart.toISOString(),
          response: r.response,
        })),
      };
      await endPlanBefore(tx, plan, originalStart);
      dropped = await dropStaleDates(tx, plan.id, originalStart, () => false);
    }

    // Clear out old undo records while we're here, then save this one.
    await tx.cancelUndo.deleteMany({ where: { createdAt: { lt: new Date(Date.now() - UNDO_WINDOW_MS) } } });
    const undo = await tx.cancelUndo.create({ data: { planId: plan.id, userId, snapshot } });
    return { groupId: plan.groupId, undoId: undo.id, expiresAt: new Date(undo.createdAt.getTime() + UNDO_WINDOW_MS), dropped };
  });
  if ("error" in result) return result;
  await deleteDetachedEvents(result.dropped);
  await syncPlanForEveryone(planId);
  return { groupId: result.groupId, undoId: result.undoId, expiresAt: result.expiresAt };
}

// Leaving during the undo window must also clear answers that an undo
// could bring back. A shortened series can look entirely in the past even
// though the saved series still has upcoming dates.
export async function removeDepartingAnswers(tx: Prisma.TransactionClient, groupId: string, userId: string) {
  const since = new Date(Date.now() - UNDO_WINDOW_MS);
  const undos = await tx.$queryRaw<{ id: string; planId: string; snapshot: CancelSnapshot }[]>`
    SELECT u.id, u."planId", u.snapshot FROM "CancelUndo" u
    JOIN "Plan" p ON p.id = u."planId"
    WHERE p."groupId" = ${groupId} AND u."createdAt" >= ${since}
    FOR UPDATE OF u`;
  const restorable: string[] = [];
  for (const { id, planId, snapshot } of undos) {
    if (snapshot.scope !== "following") continue;
    if (snapshot.seriesEnd && new Date(snapshot.seriesEnd) <= new Date()) continue;
    restorable.push(planId);
    const dateRsvps = snapshot.dateRsvps.filter((r) => r.userId !== userId);
    if (dateRsvps.length !== snapshot.dateRsvps.length) {
      await tx.cancelUndo.update({ where: { id }, data: { snapshot: { ...snapshot, dateRsvps } } });
    }
  }
  return restorable;
}

// Puts back whatever a cancellation changed, and re-adds it to everyone's
// Google Calendar. Only the person who cancelled, and only shortly after.
export async function undoCancelFor(userId: string, undoId: string): Promise<{ ok: true } | { error: string }> {
  const planId = await prisma.$transaction(async (tx) => {
    // Read the snapshot after any concurrent departure has finished editing it.
    await tx.$queryRaw`SELECT id FROM "CancelUndo" WHERE id = ${undoId} AND "userId" = ${userId} FOR UPDATE`;
    const undo = await tx.cancelUndo.findUnique({
      where: { id: undoId, userId, plan: { group: { members: { some: { userId } } } } },
    });
    if (!undo || Date.now() - undo.createdAt.getTime() > UNDO_WINDOW_MS) {
      return null;
    }
    const planId = undo.planId;
    const snapshot = undo.snapshot as CancelSnapshot;

    if (snapshot.scope === "all") {
      await tx.plan.update({ where: { id: planId }, data: { cancelledAt: null } });
    } else if (snapshot.scope === "this") {
      const originalStart = new Date(snapshot.originalStart);
      if (snapshot.previous) {
        const restored = restoreException(planId, snapshot.previous);
        await tx.planException.update({
          where: { planId_originalStart: { planId, originalStart } },
          data: restored,
        });
      } else {
        await tx.planException.deleteMany({ where: { planId, originalStart } });
      }
    } else {
      await tx.plan.update({
        where: { id: planId },
        data: {
          repeatUntil: snapshot.repeatUntil,
          repeatCount: snapshot.repeatCount,
          seriesEnd: snapshot.seriesEnd ? new Date(snapshot.seriesEnd) : null,
        },
      });
      await tx.planException.createMany({
        data: snapshot.exceptions.map((e) => restoreException(planId, e)),
        skipDuplicates: true,
      });
      // Their separate Google events were deleted; the sync below re-adds them.
      await tx.occurrenceRsvp.createMany({
        data: snapshot.dateRsvps.map((r) => ({
          planId,
          userId: r.userId,
          originalStart: new Date(r.originalStart),
          response: r.response,
        })),
        skipDuplicates: true,
      });
    }

    await tx.cancelUndo.delete({ where: { id: undoId } });
    return planId;
  });
  if (!planId) return { error: "It's too late to undo that." };
  await syncPlanForEveryone(planId);
  return { ok: true };
}
