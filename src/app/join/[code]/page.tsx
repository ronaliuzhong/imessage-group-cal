import Link from "next/link";
import { redirect } from "next/navigation";
import { IPhonePrompt } from "@/components/iphone-prompt";
import { auth } from "@/auth";
import { joinGroup } from "@/app/actions";
import { SignInButton } from "@/components/auth-buttons";
import { SubmitButton } from "@/components/submit-button";
import { prisma } from "@/lib/db";

// Where invite links land: /join/<inviteCode>. Signed-out visitors sign in
// first and come straight back here; then one tap joins the group.
export default async function JoinPage({ params }: PageProps<"/join/[code]">) {
  const { code } = await params;
  const [group, session] = await Promise.all([
    prisma.group.findUnique({
      where: { inviteCode: code },
      include: { _count: { select: { members: true } } },
    }),
    auth(),
  ]);

  if (!group) {
    return (
      <Card>
        <h1 className="text-2xl font-semibold">This invite link doesn&apos;t work</h1>
        <p className="text-secondary">
          Double-check you copied the whole link, or ask for a new one.
        </p>
        <Link href="/" className="underline">Go to Coucal</Link>
      </Card>
    );
  }

  const userId = session?.user?.id;
  if (userId) {
    const alreadyMember = await prisma.groupMember.findUnique({
      where: { groupId_userId: { groupId: group.id, userId } },
    });
    if (alreadyMember) redirect(`/groups/${group.id}`);
  }

  const count = group._count.members;
  return (
    <Card>
      <p className="text-sm uppercase tracking-wide text-secondary">You&apos;re invited to</p>
      <h1 className="text-3xl font-semibold">{group.name}</h1>
      <p className="text-secondary">
        {count} {count === 1 ? "person has" : "people have"} joined.
      </p>
      <p>
        Group members can see when you’re free and the start and end times of busy periods.
        Your personal event titles, locations and notes stay private.
      </p>
      <p className="text-secondary">
        Deleting the app doesn’t stop sharing. To stop sharing with this group, open its page on
        coucal.app and choose Leave group.
      </p>
      {userId ? (
        <form action={joinGroup.bind(null, code)}>
          <SubmitButton
            pendingLabel="Joining…"
            className="rounded-lg bg-accent px-4 py-2 font-medium text-white hover:opacity-90"
          >
            Join group
          </SubmitButton>
        </form>
      ) : (
        <SignInButton label="Sign in with Google to join" redirectTo={`/join/${code}`} />
      )}
      <IPhonePrompt />
    </Card>
  );
}

function Card({ children }: { children: React.ReactNode }) {
  return <main className="mx-auto flex w-full max-w-md flex-col gap-4 px-4 py-12 sm:px-6 sm:py-24">{children}</main>;
}
