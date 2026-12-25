import { expect, it, vi } from "vitest";
import { saveCalendarEvent, type WriteResult } from "./calendar-events";

function setup(result: WriteResult, created: string | null = "new") {
  const writer = {
    insertEvent: vi.fn(async () => created),
    replaceEvent: vi.fn(async () => result),
  };
  const remember = vi.fn(async () => {});
  const save = (id: string | null) => saveCalendarEvent(writer, "viewer", id, {}, remember);
  return { writer, remember, save };
}

it("never creates a duplicate or forgets the original ID after a failed update", async () => {
  const { writer, remember, save } = setup("failed");
  expect(await save("existing")).toBeNull();
  expect(writer.insertEvent).not.toHaveBeenCalled();
  expect(remember).not.toHaveBeenCalled();
});

it("keeps the existing ID after an update", async () => {
  const { writer, remember, save } = setup("saved");
  expect(await save("existing")).toBe("existing");
  expect(writer.insertEvent).not.toHaveBeenCalled();
  expect(remember).not.toHaveBeenCalled();
});

it.each([null, "missing"])("stores the ID of a newly created event for %s", async (id) => {
  const { writer, remember, save } = setup("missing");
  expect(await save(id)).toBe("new");
  expect(writer.insertEvent).toHaveBeenCalledTimes(1);
  expect(remember).toHaveBeenCalledWith("new");
});

it("never persists an unsuccessful insertion", async () => {
  const { remember, save } = setup("missing", null);
  expect(await save("gone")).toBeNull();
  expect(remember).not.toHaveBeenCalled();
});
