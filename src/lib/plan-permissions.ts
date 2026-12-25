// Existing group plans are shared by link. Group membership controls edits,
// while signing in unlocks attendance. Calendar discovery requires membership.
type PlanState = { cancelledAt: Date | null };

export function canEditPlan(plan: PlanState, isMember: boolean) {
  return isMember && !plan.cancelledAt;
}

export function canRsvp(plan: PlanState, viewerId?: string) {
  return Boolean(viewerId) && !plan.cancelledAt;
}

export function canSeeAttendees(viewerId?: string) {
  return Boolean(viewerId);
}
