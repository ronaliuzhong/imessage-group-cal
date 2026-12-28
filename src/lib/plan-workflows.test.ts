// Run with COUCAL_TEST_DATABASE_URL pointing to a migrated, disposable
// PostgreSQL database named coucal_test. No Google credentials are used.
import { randomBytes, randomUUID } from "node:crypto";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import { syncPlanForEveryone, deleteDetachedEvents } from "./calendar-sync";
import { cancelPlanFor, undoCancelFor } from "./plan-cancellation";
import { updatePlanFor } from "./plan-edits";
import { setRsvpFor } from "./plan-writes";
import { editablePlan, loadCalendarPlans, planViewer } from "./plans";
import { POST as cancel } from "@/app/api/app/plans/cancel/route";
import { POST as undo } from "@/app/api/app/plans/undo-cancel/route";
import { DELETE as leave } from "@/app/api/app/groups/[id]/membership/route";
import { leaveGroupFor } from "./group-membership";
import { joinGroupFor } from "./groups";
import { prisma } from "./db";

vi.mock("./app-auth", () => ({
  appUserFrom: (request: Request) => {
    const id = request.headers.get("x-test-user");
    return id ? { id } : null;
  },
}));

vi.mock("node:crypto", async (importOriginal) => {
  const crypto = await importOriginal<typeof import("node:crypto")>();
  return { ...crypto, randomBytes: vi.fn(crypto.randomBytes) };
});

vi.mock("./calendar-sync", () => ({
  syncPlanForEveryone: vi.fn(),
  syncPlanForUser: vi.fn(),
  deleteDetachedEvents: vi.fn(),
}));

vi.mock("./db", async () => {
  const url = process.env.COUCAL_TEST_DATABASE_URL;
  if (!url) return { prisma: null };
  if (new URL(url).pathname !== "/coucal_test") throw new Error("Use a disposable coucal_test database");
  const { PrismaClient } = await import("@/generated/prisma/client");
  const { PrismaPg } = await import("@prisma/adapter-pg");
  return { prisma: new PrismaClient({ adapter: new PrismaPg({ connectionString: url }) }) };
});

describe.skipIf(!process.env.COUCAL_TEST_DATABASE_URL)("plan workflows on PostgreSQL", () => {
  const id = randomUUID();
  const guest = randomUUID();
  const start = new Date("2030-01-01T12:00:00Z");
  const second = "2030-01-02T12:00:00.000Z";
  const input: import("./plan-input").PlanInput = {
    title: "Continued", location: "", notes: "", start: second, durationMinutes: 60, timeZone: "UTC",
    repeat: { freq: "DAILY", interval: 1, weekdays: [], ends: "never", untilDate: "", count: 3 },
  };

  beforeAll(async () => {
    await prisma.user.createMany({ data: [id, guest].map((userId) => ({ id: userId, email: userId + "@example.test" })) });
    await prisma.group.create({
      data: { id, name: "Test", inviteCode: id, members: { create: { userId: id } } },
    });
    await prisma.plan.create({
      data: {
        id, title: "Study", shareCode: id, groupId: id, start, end: new Date(+start + 3600000),
        repeatFreq: "DAILY", repeatCount: 3, createdById: id,
      },
    });
  });

  afterAll(async () => {
    await prisma.group.deleteMany({ where: { id } });
    await prisma.user.deleteMany({ where: { id: { in: [id, guest] } } });
    await prisma.$disconnect();
  });

  it("requires membership for editing and calendar discovery", async () => {
    const plan = await editablePlan({ shareCode: id }, id);
    expect(plan?.id).toBe(id);
    expect(await editablePlan({ id }, guest)).toBeNull();
    expect((await planViewer(plan!, guest)).canEdit).toBe(false);
    const range = { groupId: id, timeMin: start, timeMax: new Date(second) };
    expect(await loadCalendarPlans({ ...range, viewerId: guest })).toHaveLength(0);
    expect(await loadCalendarPlans({ ...range, viewerId: id })).toHaveLength(1);
  });

  it("restores a guest's per-date RSVP when undoing a partial cancellation", async () => {
    expect(await setRsvpFor(guest, id, "GOING", second)).toBe(true);
    const count = () => prisma.occurrenceRsvp.count({ where: { planId: id } });
    const result = await cancelPlanFor(id, id, "following", second);
    if ("error" in result) throw new Error(result.error);
    expect(await count()).toBe(0);
    expect(await undoCancelFor(guest, result.undoId)).toHaveProperty("error");
    expect(await undoCancelFor(id, result.undoId)).toEqual({ ok: true });
    expect(await count()).toBe(1);
    expect(await undoCancelFor(id, result.undoId)).toHaveProperty("error");
    expect(await setRsvpFor(guest, id, "NOT_GOING")).toBe(true);
    expect(await count()).toBe(0);
  });

  function post(user: string, body: object) {
    return new Request("http://localhost", {
      method: "POST", headers: { "x-test-user": user }, body: JSON.stringify(body),
    });
  }

  it("refuses missing authorization, invalid scopes and stale cancellation dates", async () => {
    const body = { planId: id, occurrence: second, scope: "this" };
    expect((await cancel(post("", body))).status).toBe(401);
    expect((await cancel(post(guest, body))).status).toBe(403);
    expect((await cancel(post(id, { ...body, scope: undefined }))).status).toBe(400);
    expect((await cancel(post(id, { ...body, occurrence: "2031-01-02T12:00:00Z" }))).status).toBe(400);
    expect((await undo(post(id, {}))).status).toBe(400);
  });

  it.each(["this", "following", "all"])("cancels and restores %s through the app API", async (scope) => {
    const response = await cancel(post(id, { planId: id, scope, occurrence: second }));
    expect(response.status).toBe(200);
    const { undoId, expiresAt } = await response.json();
    expect(Date.parse(expiresAt)).toBeGreaterThan(Date.now());
    const dates = async () => (await loadCalendarPlans({
      groupId: id, viewerId: id, timeMin: start, timeMax: new Date("2030-01-05"),
    })).length;
    expect(await dates()).toBe(scope === "this" ? 2 : scope === "following" ? 1 : 0);
    expect((await undo(post(guest, { undoId }))).status).toBe(400);
    expect((await undo(post(id, { undoId }))).status).toBe(200);
    expect(await dates()).toBe(3);
    expect((await undo(post(id, { undoId }))).status).toBe(400);
  });

  it("restores a single plan and refuses an expired undo", async () => {
    const single = await prisma.plan.create({
      data: { title: "Lunch", groupId: id, shareCode: randomUUID(), start, end: new Date(+start + 3600000) },
    });
    const body = { planId: single.id, occurrence: start.toISOString(), scope: "all" };
    const first = await (await cancel(post(id, body))).json();
    expect(await editablePlan({ id: single.id }, id)).toBeNull();
    expect((await undo(post(id, first))).status).toBe(200);
    expect(await editablePlan({ id: single.id }, id)).not.toBeNull();

    const { undoId } = await (await cancel(post(id, body))).json();
    await prisma.cancelUndo.update({ where: { id: undoId }, data: { createdAt: new Date(0) } });
    expect((await undo(post(id, { undoId }))).status).toBe(400);
    expect(await editablePlan({ id: single.id }, id)).toBeNull();
  });

  it("rolls back shortening the series when the continuation cannot be saved", async () => {
    vi.clearAllMocks();
    // Force a PostgreSQL uniqueness violation on the continuation's share code.
    const bytes = Buffer.from(id);
    await prisma.plan.update({ where: { id }, data: { shareCode: bytes.toString("base64url") } });
    vi.mocked(randomBytes).mockImplementationOnce(() => bytes);
    await expect(updatePlanFor(id, id, input, "following", second)).rejects.toMatchObject({ code: "P2002" });
    expect(await prisma.plan.findUnique({ where: { id } })).toMatchObject({ repeatCount: 3, repeatUntil: null });
    expect(syncPlanForEveryone).not.toHaveBeenCalled();
    expect(deleteDetachedEvents).not.toHaveBeenCalled();
  });
});

describe.skipIf(!process.env.COUCAL_TEST_DATABASE_URL)("group departures on PostgreSQL", () => {
  const owner = randomUUID();
  const member = randomUUID();
  const guest = randomUUID();
  const start = new Date("2035-01-01T10:00:00Z");
  const second = new Date("2035-01-02T10:00:00Z");
  const groups: string[] = [];

  beforeAll(async () => {
    await prisma.user.createMany({
      data: [owner, member, guest].map((id) => ({ id, name: id === owner ? "Sam" : "Jo", email: id + "@example.test" })),
    });
  });

  afterAll(async () => {
    await prisma.group.deleteMany({ where: { id: { in: groups } } });
    await prisma.user.deleteMany({ where: { id: { in: [owner, member, guest] } } });
    await prisma.$disconnect();
  });

  async function setup() {
    const id = randomUUID();
    groups.push(id);
    await prisma.group.create({
      data: {
        id, inviteCode: id, autoNamed: true, name: "Sam & Jo",
        members: { create: [{ userId: owner }, { userId: member }] },
        plans: { create: {
          id, title: "Lunch", shareCode: id, start, end: new Date(+start + 3600000),
          repeatFreq: "DAILY", repeatCount: 3,
        } },
      },
    });
    return id;
  }

  function remove(groupId: string, userId: string) {
    const request = new Request("http://localhost", { method: "DELETE", headers: { "x-test-user": userId } });
    return leave(request, { params: Promise.resolve({ id: groupId }) });
  }

  it("removes only the member's upcoming answers and never restores them on rejoin", async () => {
    const id = await setup();
    const past = await prisma.plan.create({
      data: { groupId: id, title: "Past", shareCode: randomUUID(), start: new Date(0), end: new Date(1), seriesEnd: new Date(1) },
    });
    await prisma.rsvp.createMany({ data: [
      { userId: member, planId: id, response: "GOING", googleEventId: "series" },
      { userId: guest, planId: id, response: "GOING", googleEventId: "guest" },
      { userId: member, planId: past.id, response: "GOING", googleEventId: "past" },
    ] });
    await prisma.occurrenceRsvp.create({
      data: { userId: member, planId: id, originalStart: second, response: "GOING", googleEventId: "date" },
    });
    expect((await remove(id, "")).status).toBe(401);
    expect((await remove(id, guest)).status).toBe(200);
    expect((await remove(id, member)).status).toBe(200);
    expect(deleteDetachedEvents).toHaveBeenLastCalledWith([
      { userId: member, googleEventId: "series" }, { userId: member, googleEventId: "date" },
    ]);
    expect((await remove(id, member)).status).toBe(200);
    expect(await editablePlan({ id }, member)).toBeNull();
    expect(await prisma.group.findUnique({ where: { id } })).toMatchObject({ name: "Sam's chat" });
    expect(await prisma.rsvp.count({ where: { planId: past.id, userId: member } })).toBe(1);
    expect(await prisma.rsvp.count({ where: { planId: id, userId: guest } })).toBe(1);
    await joinGroupFor(member, id);
    expect(await prisma.rsvp.count({ where: { planId: id, userId: member } })).toBe(0);
    expect(await prisma.occurrenceRsvp.count({ where: { planId: id } })).toBe(0);
  });

  it("revokes Undo on departure even after rejoining, only for that group", async () => {
    const id = await setup();
    const other = await setup();
    const first = await cancelPlanFor(owner, id);
    const secondGroup = await cancelPlanFor(owner, other);
    if ("error" in first || "error" in secondGroup) throw new Error("Cancellation failed");

    await leaveGroupFor(owner, id);
    expect(await undoCancelFor(owner, first.undoId)).toHaveProperty("error");
    await prisma.groupMember.create({ data: { groupId: id, userId: owner } });
    expect(await undoCancelFor(owner, first.undoId)).toHaveProperty("error");
    expect((await prisma.plan.findUniqueOrThrow({ where: { id } })).cancelledAt).not.toBeNull();
    expect(await undoCancelFor(owner, secondGroup.undoId)).toEqual({ ok: true });
  });

  it("does not resurrect departed members' answers through a later cancellation undo", async () => {
    const id = await setup();
    await prisma.occurrenceRsvp.createMany({
      data: [member, guest].map((userId) => ({ userId, planId: id, originalStart: second, response: "GOING" as const })),
    });
    const result = await cancelPlanFor(owner, id, "following", second.toISOString());
    if ("error" in result) throw new Error(result.error);
    // The remaining portion has ended by the time the member leaves.
    await prisma.plan.update({ where: { id }, data: { seriesEnd: new Date(1) } });
    await prisma.rsvp.create({ data: { planId: id, userId: member, response: "GOING" } });
    await leaveGroupFor(member, id);
    expect(await prisma.rsvp.count({ where: { planId: id, userId: member } })).toBe(0);
    expect(await undoCancelFor(owner, result.undoId)).toEqual({ ok: true });
    expect(await prisma.occurrenceRsvp.findMany({ where: { planId: id }, select: { userId: true } })).toEqual([{ userId: guest }]);
  });

  it("serializes the final departures and cleans up guest calendar events", async () => {
    const id = await setup();
    await prisma.rsvp.create({ data: { planId: id, userId: guest, response: "GOING", googleEventId: "guest-event" } });
    await Promise.all([leaveGroupFor(member, id), leaveGroupFor(owner, id)]);
    expect(await prisma.group.findUnique({ where: { id } })).toBeNull();
    expect(deleteDetachedEvents).toHaveBeenCalledWith([{ userId: guest, googleEventId: "guest-event" }]);
    expect(await joinGroupFor(member, id)).toBeNull();
  });
});
