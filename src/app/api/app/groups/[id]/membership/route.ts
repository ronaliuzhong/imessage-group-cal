import { withAppUser } from "@/lib/app-api";
import { leaveGroupFor } from "@/lib/group-membership";

// DELETE only the caller's membership. Already absent is also a success,
// so a retry after a lost response can clear the device's stale link.
export async function DELETE(request: Request, ctx: RouteContext<"/api/app/groups/[id]/membership">) {
  return withAppUser(request, async (user) => {
    const { id } = await ctx.params;
    await leaveGroupFor(user.id, id);
    return Response.json({ ok: true });
  });
}
