import { groupSummary, jsonError, withAppUser } from "@/lib/app-api";
import { computeSegments, loadPlanWindows } from "@/lib/availability";
import { loadMembersBusy } from "@/lib/calendar-data";
import { getBusyBlocks } from "@/lib/google";
import { findOccurrence } from "@/lib/plan-occurrences";
import { prisma } from "@/lib/db";
import { loadCalendarPlans, type CalendarPlan } from "@/lib/plans";

// Longest range the app can ask about at once, so nobody can make us query
// Google for a whole year.
const MAX_RANGE_MS = 8 * 24 * 60 * 60 * 1000;
// "Upcoming plans": the next few in the coming month.
const UPCOMING_MS = 30 * 24 * 60 * 60 * 1000;
const UPCOMING_COUNT = 5;

// Only what the app draws; `color` is the viewer's color for the group.
const appPlan = (p: CalendarPlan) => ({
  id: p.id,
  shareCode: p.shareCode,
  originalStart: p.originalStart,
  title: p.title,
  start: p.start,
  end: p.end,
  location: p.location,
  repeatLabel: p.repeatLabel,
  color: { hex: p.color.hex, text: p.color.text, usesDefault: p.usesDefaultColor },
  goingCount: p.going.length,
  myResponse: p.myResponse,
});

// GET ?start=<ISO time>&end=<ISO time>: who's in the group and when they're
// busy, as consecutive segments (the same math as the website's heat map).
// The app picks the range, since only it knows the person's local "today".
//
// → { group, members: [{ id, name, isYou, connected }],
//     segments: [{ start, end, busyMemberIds }],
//     plans: [...in the range], upcoming: [...next few] }
// `connected: false` = we can't read their calendar; they're left out of the
// segments (the app lists them under "Waiting for...").
export async function GET(request: Request, ctx: RouteContext<"/api/app/groups/[id]/availability">) {
  const started = performance.now();
  return withAppUser(request, async (user) => {
    const { id } = await ctx.params;
    const params = new URL(request.url).searchParams;
    const start = new Date(params.get("start") ?? "");
    const end = new Date(params.get("end") ?? "");
    if (Number.isNaN(start.getTime()) || Number.isNaN(end.getTime()) || start >= end) {
      return jsonError("Send a start and end time.", 400);
    }
    if (end.getTime() - start.getTime() > MAX_RANGE_MS) {
      return jsonError("That time range is too long.", 400);
    }

    const group = await prisma.group.findUnique({
      where: { id },
      include: {
        members: {
          orderBy: { joinedAt: "asc" },
          include: { user: { select: { id: true, name: true, email: true } } },
        },
      },
    });
    // Same answer for "not a member" and "no such group", like the website.
    if (!group || !group.members.some((m) => m.userId === user.id)) {
      return jsonError("Group not found.", 404);
    }

    // An edit needs a yes/no answer for one proposed interval, not the
    // calendars or event identifiers used to derive it.
    const editing = params.get("editing");
    if (editing) {
      const original = new Date(params.get("originalStart") ?? "");
      if (Number.isNaN(original.getTime()) || end.getTime() - start.getTime() > 86400000) {
        return jsonError("Invalid edit interval.", 400);
      }
      const plan = await prisma.plan.findFirst({
        where: { id: editing, groupId: id, cancelledAt: null },
        include: {
          exceptions: true,
          rsvps: { include: { user: { select: { appCalendarId: true } } } },
          occurrenceRsvps: { where: { originalStart: original }, include: { user: { select: { appCalendarId: true } } } },
        },
      });
      if (!plan || !findOccurrence(plan, plan.exceptions, original)) return jsonError("Plan not found.", 404);
      const checks = await Promise.allSettled(group.members.map(async ({ user: member }) => {
        const series = plan.rsvps.find(r => r.userId === member.id);
        const date = plan.occurrenceRsvps.find(r => r.userId === member.id);
        const calendarId = (date ?? series)?.user.appCalendarId;
        const skip = calendarId && (series?.googleEventId || date?.googleEventId) ? {
          calendarId, eventId: series?.googleEventId ?? null,
          standaloneId: date?.googleEventId ?? null, originalStart: original,
        } : undefined;
        const blocks = await getBusyBlocks(member.id, start, end, { exclude: skip });
        return blocks.some(b => Date.parse(b.start) < end.getTime() && Date.parse(b.end) > start.getTime());
      }));
      return Response.json({
        busyNames: group.members.flatMap(({ user: member }, index) => {
          const check = checks[index];
          return check.status === "fulfilled" && check.value
            ? [member.id === user.id ? "You" : member.name ?? member.email] : [];
        }),
        incomplete: checks.some(check => check.status === "rejected"),
      });
    }

    const now = new Date();
    const timings: string[] = [];
    async function measure<T>(name: string, work: Promise<T>) {
      const before = performance.now();
      const value = await work;
      timings.push(name + ";dur=" + Math.round(performance.now() - before));
      return value;
    }
    const [members, [plans, soon]] = await Promise.all([
      measure("calendars", loadMembersBusy(group.members.map((m) => m.user), start, end)),
      measure("plans", loadPlanWindows(start, end, now, new Date(now.getTime() + UPCOMING_MS),
        (timeMin, timeMax) => loadCalendarPlans({ viewerId: user.id, groupId: id, timeMin, timeMax }))),
    ]);
    const connected = members.filter((m) => m.busy !== null);
    const segments = computeSegments(
      connected.map((m) => ({ memberId: m.id, busy: m.busy! })),
      start.getTime(),
      end.getTime(),
    );

    const response = Response.json({
      group: await groupSummary(group),
      members: members.map((m) => ({ id: m.id, name: m.name, isYou: m.id === user.id, connected: m.busy !== null })),
      segments: segments.map((s) => ({
        start: new Date(s.start).toISOString(),
        end: new Date(s.end).toISOString(),
        busyMemberIds: s.busyMemberIds,
      })),
      // Plans (each date of repeating ones) drawn on the calendar, and the
      // next few coming up, in the same shape the website uses.
      plans: plans.map(appPlan),
      upcoming: soon
        .sort((a, b) => a.start.localeCompare(b.start))
        .slice(0, UPCOMING_COUNT)
        .map(appPlan),
    });
    timings.push("total;dur=" + Math.round(performance.now() - started));
    response.headers.set("Server-Timing", timings.join(", "));
    return response;
  });
}
