import { expect, it, vi } from "vitest";
import { conflicts, editBusyBlocks } from "./edit-busy";

const start = new Date("2026-12-31T15:00:00Z");
const end = new Date("2026-12-31T16:00:00Z");
const skip = { calendarId: "coucal", eventId: "coffee", standaloneId: "one", originalStart: start };
const event = { id: "coffee", start: { dateTime: start.toISOString() }, end: { dateTime: end.toISOString() } };
const busy = [{ start: start.toISOString(), end: end.toISOString() }];

it("keeps a personal appointment inside Coffee without reading any events", async () => {
  const personal = [{ start: start.toISOString(), end: "2026-12-31T15:30:00Z" }];
  const list = vi.fn(async () => false);
  expect(await editBusyBlocks({ coucal: { busy }, primary: { busy: personal } }, 2, skip, list)).toEqual(personal);
  expect(list).not.toHaveBeenCalled();
});

it("ignores only the linked event and preserves another simultaneous plan", async () => {
  const other = { ...event, id: "tennis" };
  const check = (events: typeof event[]) => editBusyBlocks({ coucal: { busy } }, 1, skip,
    async s => events.some(e => conflicts(e, s, start, end, "UTC")));
  expect(await check([event])).toEqual([]);
  expect(await check([event, other])).toEqual(busy);
  expect(await check([{ ...event, id: "one" }])).toEqual([]);
});

it("matches recurring instances by original time, even when moved", () => {
  const instance = { ...event, id: "instance", recurringEventId: "coffee" };
  expect(conflicts({ ...instance, originalStartTime: event.start }, skip, start, end, "UTC")).toBe(false);
  expect(conflicts({ ...instance, originalStartTime: event.end }, skip, start, end, "UTC")).toBe(true);
});

it("does not claim availability when a calendar fails", async () => {
  await expect(editBusyBlocks({ primary: { errors: ["failed"] } }, 1, undefined, async () => false)).rejects.toThrow();
});
