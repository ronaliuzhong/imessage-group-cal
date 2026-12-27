import { dateFromValue, jsonBody, jsonError, withAppUser } from "@/lib/app-api";
import { cancelPlanFor } from "@/lib/plan-cancellation";

// Require an explicit scope and the original date, even for a moved occurrence.
// A malformed request must never default to cancelling an entire series.
export async function POST(request: Request) {
  return withAppUser(request, async (user) => {
    const body = await jsonBody(request);
    const { planId, scope, occurrence } = body ?? {};
    if (typeof planId !== "string" || !planId.trim()) return jsonError("Choose a plan.", 400);
    if (scope !== "this" && scope !== "following" && scope !== "all") {
      return jsonError("Choose which dates to cancel.", 400);
    }
    const date = dateFromValue(occurrence);
    if (!date) return jsonError("Invalid date.", 400);

    const result = await cancelPlanFor(user.id, planId, scope, date.toISOString());
    if ("error" in result) {
      return jsonError(result.error, result.error === "This plan can't be cancelled." ? 403 : 400);
    }
    return Response.json({ undoId: result.undoId, expiresAt: result.expiresAt });
  });
}
