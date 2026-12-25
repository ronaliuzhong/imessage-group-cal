import { expect, it } from "vitest";
import { canEditPlan, canRsvp, canSeeAttendees } from "./plan-permissions";

it("lets signed-in link recipients RSVP without giving them edit access", () => {
  const plan = { cancelledAt: null };
  expect(canRsvp(plan, "guest")).toBe(true);
  expect(canSeeAttendees("guest")).toBe(true);
  expect(canEditPlan(plan, false)).toBe(false);
  expect(canEditPlan(plan, true)).toBe(true);
});

it("hides attendee names and RSVP controls from anonymous visitors", () => {
  expect(canSeeAttendees()).toBe(false);
  expect(canRsvp({ cancelledAt: null })).toBe(false);
});

it("blocks changes to cancelled plans even for members", () => {
  const plan = { cancelledAt: new Date() };
  expect(canEditPlan(plan, true)).toBe(false);
  expect(canRsvp(plan, "member")).toBe(false);
});
