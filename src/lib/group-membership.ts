import { deleteDetachedEvents } from "@/lib/calendar-sync";
import { prisma } from "@/lib/db";
import { autoGroupName, firstName } from "@/lib/groups";
import { removeDepartingAnswers } from "@/lib/plan-cancellation";

export const upcomingIn = (groupId: string) => ({
  groupId,
  OR: [{ seriesEnd: null }, { seriesEnd: { gt: new Date() } }],
});

// Both clients use the authenticated user's ID. Repeated requests are safe:
// people can RSVP as guests without belonging to the group.
export async function leaveGroupFor(userId: string, groupId: string) {
  const events = await prisma.$transaction(async (tx) => {
    // Serialize departures so two members leaving together can't strand
    // an empty group. A concurrent join also needs this row for its FK.
    await tx.$queryRaw`SELECT id FROM "Group" WHERE id = ${groupId} FOR UPDATE`;
    const removed = await tx.groupMember.deleteMany({ where: { groupId, userId } });
    if (!removed.count) return [];

    const group = await tx.group.findUniqueOrThrow({
      where: { id: groupId },
      select: { autoNamed: true, _count: { select: { members: true } } },
    });
    const last = group._count.members === 0;
    // Deleting the group cascades to guest answers too. Save their event
    // IDs before deletion so Google Calendar can be cleaned up afterwards.
    const restorable = last ? [] : await removeDepartingAnswers(tx, groupId, userId);
    const plan = upcomingIn(groupId);
    const where = {
      plan: { groupId, OR: [...plan.OR, { id: { in: restorable } }] },
      ...(last ? {} : { userId }),
    };
    const select = { userId: true, googleEventId: true };
    const detached = [
      ...await tx.rsvp.findMany({ where, select }),
      ...await tx.occurrenceRsvp.findMany({ where, select }),
    ];
    if (last) {
      await tx.group.delete({ where: { id: groupId } });
      return detached;
    }

    // Rejoining must not revive an Undo still open on another device.
    await tx.cancelUndo.deleteMany({ where: { userId, plan: { groupId } } });
    await tx.rsvp.deleteMany({ where });
    await tx.occurrenceRsvp.deleteMany({ where });

    if (group.autoNamed) {
      const remaining = await tx.groupMember.findMany({
        where: { groupId }, orderBy: { joinedAt: "asc" },
        select: { user: { select: { name: true, email: true } } },
      });
      const name = autoGroupName(remaining.map(({ user }) => firstName(user)));
      await tx.group.update({ where: { id: groupId }, data: { name } });
    }
    return detached;
  });
  await deleteDetachedEvents(events);
}
