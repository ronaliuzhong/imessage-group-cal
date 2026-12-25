// Run with COUCAL_TEST_DATABASE_URL pointing to a migrated, disposable
// PostgreSQL database named coucal_test. No Google credentials are used.
import { randomBytes, randomUUID } from "node:crypto";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import { syncPlanForEveryone, deleteDetachedEvents } from "./calendar-sync";
import { cancelPlanFor, undoCancelFor } from "./plan-cancellation";
import { updatePlanFor } from "./plan-edits";
import { setRsvpFor } from "./plan-writes";
import { editablePlan, loadCalendarPlans, planViewer } from "./plans";
import { prisma } from "./db";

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
