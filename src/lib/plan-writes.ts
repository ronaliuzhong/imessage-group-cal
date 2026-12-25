import { canRsvp } from "@/lib/plan-permissions";
import { randomBytes } from "node:crypto";
import type { Plan } from "@/generated/prisma/client";
import { deleteDetachedEvents, syncPlanForUser } from "@/lib/calendar-sync";
import { normalizeColor } from "@/lib/colors";
import { prisma } from "@/lib/db";
import { parsePlanInput, type PlanInput } from "@/lib/plan-input";
import { resolvePlanScope } from "@/lib/plan-scope";

// Creating plans and answering them. Shared by the website's Server Actions
// and the iPhone app's endpoints, so both behave the same (including keeping
// Google Calendar in step).

// Creates a plan in a group `userId` belongs to. The organizer is marked as
// going and it's added to their Google Calendar.
export async function createPlanFor(
  userId: string,
  groupId: string,
  input: PlanInput,
): Promise<{ plan: Plan } | { error: string }> {
  const membership = await prisma.groupMember.findUnique({
    where: { groupId_userId: { groupId, userId } },
  });
  if (!membership) return { error: "You're not in this group." };

  const parsed = parsePlanInput(input);
  if ("error" in parsed) return parsed;

  const plan = await prisma.plan.create({
    data: {
      ...parsed.fields,
      groupId,
      createdById: userId,
      shareCode: randomBytes(12).toString("base64url"),
      // The organizer is presumably going to their own plan (all of it).
      rsvps: { create: { userId, response: "GOING" } },
    },
  });
  await syncPlanForUser(plan.id, userId);
  return { plan };
}

// Going / can't make it. For repeating plans, `occurrence` is the date being
// answered ("just this one"); leaving it out answers every date ("all of
// them"), replacing any per-date answers. Their Google Calendar is updated to
// match. Returns false if the plan or requested date is unavailable.
export async function setRsvpFor(
  userId: string,
  planId: string,
  response: "GOING" | "NOT_GOING",
  occurrence?: string | null,
) {
  const dropped = await prisma.$transaction(async (tx) => {
    const plan = await tx.plan.findUnique({ where: { id: planId }, include: { exceptions: true } });
    if (!plan || !canRsvp(plan, userId)) return null;

    const target = resolvePlanScope(plan, occurrence == null ? "all" : "this", occurrence);
    if ("error" in target) return null;
    const { originalStart } = target;
    if (originalStart) {
      await tx.occurrenceRsvp.upsert({
        where: { planId_userId_originalStart: { planId, userId, originalStart } },
        create: { planId, userId, originalStart, response },
        update: { response },
      });
      return [];
    } else {
      // "All of them" replaces any per-date answers, like Google Calendar.
      const dateRsvps = await tx.occurrenceRsvp.findMany({ where: { planId, userId } });
      await tx.occurrenceRsvp.deleteMany({ where: { planId, userId } });
      await tx.rsvp.upsert({
        where: { planId_userId: { planId, userId } },
        create: { planId, userId, response },
        update: { response },
      });
      return dateRsvps;
    }
  });
  if (!dropped) return false;
  await deleteDetachedEvents(dropped);
  await syncPlanForUser(planId, userId);
  return true;
}

// Someone's own color for a plan (null = back to their group color). Only
// they see it; their Google Calendar event is recolored to match. Returns
// false if there's no such plan.
export async function setPlanColorFor(userId: string, planId: string, value: string | null) {
  const plan = await prisma.plan.findUnique({ where: { id: planId }, select: { id: true } });
  if (!plan) return false;
  if (value === null) {
    await prisma.planColor.deleteMany({ where: { planId, userId } });
  } else {
    // normalizeColor() turns anything unrecognized into the default.
    const color = normalizeColor(value);
    await prisma.planColor.upsert({
      where: { planId_userId: { planId, userId } },
      create: { planId, userId, color },
      update: { color },
    });
  }
  await syncPlanForUser(planId, userId);
  return true;
}

