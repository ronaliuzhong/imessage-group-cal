import { jsonBody, jsonError, withAppUser } from "@/lib/app-api";
import { undoCancelFor } from "@/lib/plan-cancellation";

export async function POST(request: Request) {
  return withAppUser(request, async (user) => {
    const undoId = (await jsonBody(request))?.undoId;
    if (typeof undoId !== "string" || !undoId.trim()) return jsonError("Choose a cancellation.", 400);

    const result = await undoCancelFor(user.id, undoId);
    if ("error" in result) return jsonError(result.error, 400);
    return Response.json(result);
  });
}
