import type { Prisma } from "@/generated/prisma/client";
import { editablePlan, type EditablePlan } from "@/lib/plans";
import { randomBytes } from "node:crypto";
import { deleteDetachedEvents, syncPlanForEveryone } from "@/lib/calendar-sync";
import { prisma } from "@/lib/db";
import { carryOverDates, planAllEdit } from "@/lib/edit-all";
import { parsePlanInput, repeatChanged, type PlanFields, type PlanInput } from "@/lib/plan-input";
import { ruleOf, shiftWeekdays } from "@/lib/plan-occurrences";
import { resolvePlanScope, type EditScope } from "@/lib/plan-scope";
import { isOccurrenceStart, localDate, seriesEnd } from "@/lib/recurrence";

// Editing plans. Shared by the website's Server Actions and the iPhone app's
// endpoints, so both behave the same (including keeping everyone's Google
// Calendar in step).

// For repeating plans: which dates an edit or cancellation applies to.
export type { EditScope } from "@/lib/plan-scope";

// "YYYY-MM-DD" minus one day.
function dayBefore(date: string): string {
  const [y, m, d] = date.split("-").map(Number);
  return new Date(Date.UTC(y, m - 1, d - 1)).toISOString().slice(0, 10);
}

// Ends a repeating plan just before `splitAt` (for "this and following").
export async function endPlanBefore(tx: Prisma.TransactionClient, plan: EditablePlan, splitAt: Date) {
  const repeatUntil = dayBefore(localDate(splitAt, plan.timeZone));
  const timing = { ...plan, repeatUntil, repeatCount: null };
  await tx.plan.update({
    where: { id: plan.id },
    data: { repeatUntil, repeatCount: null, seriesEnd: seriesEnd(ruleOf(timing)) },
  });
}

// Deletes one-off changes and per-date answers from `from` onward that no
// longer match a real date of the plan (e.g. after its time changed). The
// caller removes detached Google events only after the transaction commits.
export async function dropStaleDates(
  tx: Prisma.TransactionClient,
  planId: string,
  from: Date,
  stillValid: (originalStart: Date) => boolean,
) {
  const [exceptions, dateRsvps] = await Promise.all([
    tx.planException.findMany({ where: { planId, originalStart: { gte: from } } }),
    tx.occurrenceRsvp.findMany({ where: { planId, originalStart: { gte: from } } }),
  ]);
  const stale = (d: Date) => !stillValid(d);
  const dropped = dateRsvps.filter((r) => stale(r.originalStart));
  await tx.planException.deleteMany({
    where: { planId, originalStart: { in: exceptions.filter((e) => stale(e.originalStart)).map((e) => e.originalStart) } },
  });
  await tx.occurrenceRsvp.deleteMany({
    where: { planId, originalStart: { in: dropped.map((r) => r.originalStart) } },
  });
  return dropped;
}

// Edits a plan. For repeating plans `scope` says which dates: just the one
// being viewed ("this"), it and every later one ("following"), or all.
// Afterwards everyone's Google Calendar is updated to match.
export async function updatePlanFor(
  userId: string,
  planId: string,
  input: PlanInput,
  scope: EditScope = "all",
  occurrence?: string | null,
): Promise<{ shareCode: string } | { error: string }> {
  const result = await prisma.$transaction(async (tx) => {
    const plan = await editablePlan({ id: planId }, userId, tx);
    if (!plan) return { error: "This plan can't be edited." };
    const parsed = parsePlanInput(input);
    if ("error" in parsed) return parsed;

    const target = resolvePlanScope(plan, scope, occurrence);
    if ("error" in target) return target;

    if (target.scope === "this") {
      if (repeatChanged(parsed.fields, plan)) {
        return { error: "To change how it repeats, choose “This and following events” or “All events”." };
      }
      await saveOneDateEdit(tx, plan, target.originalStart, parsed.fields);
      return { plan, dropped: [] };
    }

    if (target.scope === "following") {
      return splitPlan(tx, plan, target.originalStart, parsed.fields);
    }

    return editAllDates(tx, plan, input, parsed.fields, target.originalStart);
  });
  if ("error" in result) return { error: result.error };
  await deleteDetachedEvents(result.dropped);
  const ids = new Set([planId, result.plan.id]);
  await Promise.all([...ids].map(syncPlanForEveryone));
  return { shareCode: result.plan.shareCode };
}

// "Edit all events" (see src/lib/edit-all.ts for the rules): saves the new
// details for the whole plan, then moves or clears per-date changes and RSVPs.
async function editAllDates(
  tx: Prisma.TransactionClient,
  plan: EditablePlan,
  input: PlanInput,
  form: PlanFields,
  originalStart: Date | null,
) {
  const { input: allInput, edited, dayShift } = planAllEdit(plan, plan.exceptions, input, form, originalStart);
  const saved = parsePlanInput(allInput);
  if ("error" in saved) return saved;
  const fields = saved.fields;
  await tx.plan.update({ where: { id: plan.id }, data: fields });

  // Did the repeat pattern itself change (not just move with the date)?
  const patternChanged = repeatChanged(fields, {
    ...plan,
    repeatWeekdays: plan.repeatFreq === "WEEKLY" ? shiftWeekdays(plan.repeatWeekdays, dayShift) : plan.repeatWeekdays,
  });
  const dateRsvps = await tx.occurrenceRsvp.findMany({ where: { planId: plan.id } });
  const carried = carryOverDates(plan, { ...plan, ...fields }, plan.exceptions, dateRsvps, edited, patternChanged);

  // Replace them all at once: the date is part of each row's identity, so
  // moving rows one by one could collide with each other.
  await tx.planException.deleteMany({ where: { planId: plan.id } });
  await tx.planException.createMany({ data: carried.exceptions.map((e) => ({ ...e, planId: plan.id })) });
  await tx.occurrenceRsvp.deleteMany({ where: { planId: plan.id } });
  await tx.occurrenceRsvp.createMany({
    data: carried.dateRsvps.map((r) => ({
      planId: plan.id,
      userId: r.userId,
      originalStart: r.originalStart,
      response: r.response,
      googleEventId: r.googleEventId,
    })),
  });
  return { plan, dropped: carried.droppedRsvps };
}

// "Edit this event": records how this one date differs from the plan.
async function saveOneDateEdit(tx: Prisma.TransactionClient, plan: EditablePlan, originalStart: Date, fields: PlanFields) {
  const duration = plan.end.getTime() - plan.start.getTime();
  const changes = {
    title: fields.title !== plan.title ? fields.title : null,
    // "" = removed for this date; null = same as the plan.
    location: fields.location !== plan.location ? (fields.location ?? "") : null,
    notes: fields.notes !== plan.notes ? (fields.notes ?? "") : null,
    start: fields.start.getTime() !== originalStart.getTime() ? fields.start : null,
    end: fields.end.getTime() !== originalStart.getTime() + duration ? fields.end : null,
  };
  const where = { planId_originalStart: { planId: plan.id, originalStart } };
  if (Object.values(changes).every((v) => v === null)) {
    // Back to matching the plan: no exception needed.
    await tx.planException.deleteMany({ where: { planId: plan.id, originalStart, cancelled: false } });
    return;
  }
  await tx.planException.upsert({
    where,
    create: { planId: plan.id, originalStart, ...changes },
    update: changes,
  });
}

// "Edit this and following events": the plan stops just before this date and
// continues as a new plan with the new details (like Google Calendar). The
// new plan gets its own link; the old one points to it.
async function splitPlan(tx: Prisma.TransactionClient, plan: EditablePlan, splitAt: Date, fields: PlanFields) {
  await endPlanBefore(tx, plan, splitAt);
  const continued = await tx.plan.create({
    data: {
      ...fields,
      groupId: plan.groupId,
      createdById: plan.createdById,
      splitFromId: plan.id,
      shareCode: randomBytes(12).toString("base64url"),
    },
  });

  // Everyone's answer to the whole plan carries over to the rest of it.
  const rsvps = await tx.rsvp.findMany({ where: { planId: plan.id } });
  await tx.rsvp.createMany({
    data: rsvps.map((r) => ({ planId: continued.id, userId: r.userId, response: r.response })),
  });

  // One-off changes and per-date answers from here on move to the new plan
  // if their date still exists in it; otherwise they're dropped.
  const rule = ruleOf(fields);
  const dropped = await dropStaleDates(tx, plan.id, splitAt, (d) => isOccurrenceStart(rule, d));
  await tx.planException.updateMany({
    where: { planId: plan.id, originalStart: { gte: splitAt } },
    data: { planId: continued.id },
  });
  await tx.occurrenceRsvp.updateMany({
    where: { planId: plan.id, originalStart: { gte: splitAt } },
    data: { planId: continued.id },
  });

  return { plan: continued, dropped };
}
