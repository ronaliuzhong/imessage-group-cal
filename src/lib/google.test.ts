import { expect, test, vi } from "vitest";
import { FREEBUSY_SCOPE, CALENDAR_LIST_SCOPE, getBusyBlocks } from "./google";

const account = vi.hoisted(() => vi.fn());
vi.mock("@/lib/db", () => ({ prisma: {
  account: { findFirst: account },
  calendarPreference: { findMany: async () => [] },
} }));
vi.mock("@/lib/crypto", () => ({ decrypt: (value: string) => value }));

test("calendar list and free/busy share one account lookup per request", async () => {
  account.mockResolvedValue({
    scope: FREEBUSY_SCOPE + " " + CALENDAR_LIST_SCOPE,
    access_token: "fixture", refresh_token: "fixture", expires_at: Date.now() / 1000 + 3600,
  });
  const fetchMock = vi.fn()
    .mockResolvedValueOnce(Response.json({ items: [{ id: "main", primary: true }] }))
    .mockResolvedValueOnce(Response.json({ calendars: { main: { busy: [] } } }));
  vi.stubGlobal("fetch", fetchMock);
  try {
    expect(await getBusyBlocks("user", new Date(0), new Date(3600000))).toEqual([]);
    expect(account).toHaveBeenCalledTimes(1);
    expect(fetchMock).toHaveBeenCalledTimes(2);
    expect(JSON.parse(fetchMock.mock.calls[1][1].body).items).toEqual([{ id: "main" }]);
  } finally {
    vi.unstubAllGlobals();
  }
});
