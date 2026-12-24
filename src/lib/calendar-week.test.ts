import { expect, it } from "vitest";
import { fetchWindow } from "./calendar-week";

it.each([0, 1, 52])("covers the entire local week at offset %i", (offset) => {
  const hour = 3_600_000;
  for (const zone of [-12, -5, 5.5, 14]) {
    const sunday = Date.UTC(2026, 0, 4) - zone * hour;
    const start = sunday + offset * 7 * 24 * hour;
    for (let day = 0; day < 7; day++) {
      for (const minute of [0, 1439]) {
        const now = new Date(sunday + day * 24 * hour + minute * 60_000);
        const { timeMin, timeMax } = fetchWindow(offset, now);
        expect(timeMin.getTime()).toBeLessThanOrEqual(start);
        expect(timeMax.getTime()).toBeGreaterThanOrEqual(start + 7 * 24 * hour);
      }
    }
  }
});
