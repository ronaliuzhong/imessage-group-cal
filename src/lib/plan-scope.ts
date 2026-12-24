import { findOccurrence, type ExceptionRow, type PlanDetails } from "@/lib/plan-occurrences";

export type EditScope = "this" | "following" | "all";

type Target =
  | { scope: "all"; originalStart: Date | null }
  | { scope: "this" | "following"; originalStart: Date }
  | { error: string };

// A stale or missing date must never turn a single-date request into a
// series-wide change. All-date edits may still use a date as their anchor.
export function resolvePlanScope(
  plan: PlanDetails & { exceptions: ExceptionRow[] },
  scope: EditScope,
  value?: string | null,
): Target {
  if (scope === "all" && (value == null || !plan.repeatFreq)) return { scope, originalStart: null };
  if (scope !== "this" && scope !== "following" && scope !== "all") {
    return { error: "Choose which dates to change." };
  }
  const date = typeof value === "string" ? new Date(value) : null;
  if (!plan.repeatFreq || !date || !Number.isFinite(date.getTime()) || !findOccurrence(plan, plan.exceptions, date)) {
    return { error: "This date is unavailable. Refresh the plan and try again." };
  }
  if (scope === "following" && date.getTime() === plan.start.getTime()) {
    return { scope: "all", originalStart: date };
  }
  return { scope, originalStart: date };
}
