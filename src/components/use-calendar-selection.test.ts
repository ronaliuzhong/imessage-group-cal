import { expect, it } from "vitest";
import { rangeFor } from "./use-calendar-selection";

it("snaps both ends of a backwards mouse drag", () => {
  expect(rangeFor({ touch: false, downMinute: 617 }, 584)).toEqual({ start: 570, end: 630 });
});

it("starts a touch selection at one hour and allows resizing", () => {
  const press = { touch: true, downMinute: 610 };
  expect(rangeFor(press, 610)).toEqual({ start: 600, end: 660 });
  expect(rangeFor(press, 500)).toEqual({ start: 600, end: 615 });
});

it.each([true, false])("keeps the last slot within the day (touch %s)", (touch) => {
  expect(rangeFor({ touch, downMinute: 1440 }, 1440)).toEqual({ start: 1425, end: 1440 });
});
