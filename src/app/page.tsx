import Link from "next/link";
import { auth } from "@/auth";
import { createGroup } from "@/app/actions";
import { AppHeader } from "@/components/app-header";
import { SignInButton } from "@/components/auth-buttons";
import { ReconnectNotice } from "@/components/reconnect-notice";
import { SubmitButton } from "@/components/submit-button";
import { WeekCalendar } from "@/components/week-calendar";
import { CalendarSettings } from "@/components/calendar-settings";
import { DeleteAccountButton } from "@/components/delete-account-button";
import { ColorPicker } from "@/components/color-picker";
import { Bird } from "@/components/logo";
import { viewerGroupColor } from "@/lib/colors";
import { loadMembersBusy } from "@/lib/calendar-data";
import { fetchWindow, parseWeekOffset } from "@/lib/calendar-week";
import { prisma } from "@/lib/db";
import { getGrantedScopes, listCalendars } from "@/lib/google";
import { loadCalendarPlans } from "@/lib/plans";

// A Server Component: runs on the server for each request, so it can read the
// session and talk to Google and the database directly.
export default async function Home({ searchParams }: PageProps<"/">) {
  const session = await auth();
  if (!session?.user?.id) return <Landing deleted={(await searchParams).deleted === "1"} />;

  const userId = session.user.id;
  const weekOffset = parseWeekOffset((await searchParams).week);
  const { timeMin, timeMax } = fetchWindow(weekOffset);

  // Both lookups are independent, so run them at the same time.
  const [user, memberships] = await Promise.all([
    prisma.user.findUniqueOrThrow({ where: { id: userId }, select: { id: true, name: true, email: true } }),
    prisma.groupMember.findMany({
      where: { userId },
      include: { group: { include: { _count: { select: { members: true } } } } },
      orderBy: { joinedAt: "desc" },
    }),
  ]);
  // listCalendars is cached per request, so the busy lookup reuses this result.
  // If it fails (e.g. calendar not connected) the reconnect notice covers it.
  const [[me], calendars, scopes, plans] = await Promise.all([
    loadMembersBusy([user], timeMin, timeMax),
    listCalendars(userId).catch(() => undefined),
    getGrantedScopes(userId),
    loadCalendarPlans({ viewerId: userId, timeMin, timeMax, hideDeclined: true }),
  ]);
  // Permissions added after this person first signed in (or that they unticked).
  const missing = [
    !scopes.calendarList && "include your other calendars too (like classes or work)",
    !scopes.appCalendar && "add plans you're going to straight to your Google Calendar",
  ].filter(Boolean);

  return (
    <main className="mx-auto flex w-full max-w-6xl flex-col gap-6 px-3 py-4 sm:px-6 sm:py-8">
      <AppHeader userName={me.name} />

      <div className="grid gap-8 lg:grid-cols-[minmax(0,1fr)_18rem]">
        <section className="flex flex-col gap-3">
          <div className="flex items-center justify-between gap-3">
            <h1 className="text-2xl font-semibold">Your week</h1>
            {/* On wider screens the group list is already beside the calendar. */}
            <a
              href="#groups"
              className="flex items-center gap-2 rounded-lg border border-line bg-surface px-3 py-2 text-sm font-medium hover:bg-muted lg:hidden"
            >
              Groups
              <span aria-hidden="true" className="text-accent">↓</span>
            </a>
          </div>
          {me.busy && missing.length > 0 && (
            <div className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-warning/40 bg-warning-fill px-4 py-3 text-sm">
              <div>
                <p>Reconnect Google so Coucal can:</p>
                <ul className="list-disc pl-5">
                  {missing.map((reason) => (
                    <li key={String(reason)}>{reason}</li>
                  ))}
                </ul>
              </div>
              <SignInButton label="Reconnect Google Calendar" />
            </div>
          )}
          {me.busy ? (
            <WeekCalendar
              members={[me]}
              viewerId={userId}
              weekOffset={weekOffset}
              variant="personal"
              plans={plans}
              showPlanGroup
            />
          ) : (
            <ReconnectNotice />
          )}
        </section>

        <aside className="flex flex-col gap-4">
          <h2 id="groups" tabIndex={-1} className="scroll-mt-4 text-lg font-medium">Your groups</h2>
          {memberships.length === 0 ? (
            <p className="text-sm text-secondary">
              No groups yet. Create one, then text the invite link to your friends.
            </p>
          ) : (
            <ul className="flex flex-col gap-2">
              {memberships.map(({ group, color }) => (
                <li key={group.id}>
                  <Link
                    href={`/groups/${group.id}`}
                    className="block rounded-lg border border-line border-l-4 px-4 py-3 hover:bg-muted bg-surface"
                    style={{ borderLeftColor: viewerGroupColor(group, { color }).hex }}
                  >
                    <div className="font-medium">{group.name}</div>
                    <div className="text-sm text-secondary">
                      {group._count.members} {group._count.members === 1 ? "member" : "members"}
                    </div>
                  </Link>
                </li>
              ))}
            </ul>
          )}

          <form action={createGroup} className="flex flex-col gap-2 rounded-lg border border-dashed border-line p-4">
            <label htmlFor="group-name" className="text-sm font-medium">
              New group
            </label>
            <input
              id="group-name"
              name="name"
              required
              maxLength={60}
              placeholder="Group Chat Name"
              className="rounded-md border border-line bg-surface px-3 py-2"
            />
            <ColorPicker name="color" />
            <SubmitButton
              pendingLabel="Creating…"
              className="rounded-lg bg-accent px-4 py-2 font-medium text-white hover:opacity-90"
            >
              Create group
            </SubmitButton>
          </form>

          {calendars && <CalendarSettings calendars={calendars} />}

          <DeleteAccountButton />
        </aside>
      </div>
    </main>
  );
}

// The public homepage: what Coucal is, how it works, and exactly what it can
// see in someone's Google Calendar (Google's review checks for this).
function Landing({ deleted }: { deleted: boolean }) {
  const steps = [
    "Sign in with Google and allow Coucal to see when you're busy.",
    "In an iMessage group chat, open Coucal and send the invite. Friends join by tapping it. On the web, share the group's invite link instead.",
    "Coucal shows the times when everyone in the group is free. Tap one to propose a plan.",
    "Everyone who taps Going gets the plan added to their Google Calendar.",
  ];
  return (
    <main className="mx-auto flex w-full max-w-xl flex-col gap-8 px-4 py-10 sm:py-16">
      {deleted && (
        <p className="rounded-xl bg-surface px-4 py-3 text-sm">
          Your account was deleted. Thanks for trying Coucal.
        </p>
      )}
      <section className="flex flex-col gap-4">
        <Bird className="h-16 w-auto self-start text-accent" />
        <h1 className="text-4xl font-bold">Coucal</h1>
        <p className="text-lg">
          Coucal shows when everyone in a group chat is free, using each person&apos;s Google Calendar. It sees
          only when you&apos;re busy, not what your events are.
        </p>
        <div>
          <SignInButton label="Sign in with Google" />
        </div>
        <p className="text-sm text-secondary">
          Available on the web. The iMessage app for iPhone is in testing.
        </p>
      </section>

      <Group title="How it works">
        <ol className="flex list-decimal flex-col gap-3 pl-5">
          {steps.map((step) => (
            <li key={step}>{step}</li>
          ))}
        </ol>
      </Group>

      <Group title="What Coucal can see in your Google account">
        <ul className="flex list-disc flex-col gap-3 pl-5">
          <li>When you&apos;re busy or free, from the calendars you own. Not event names, places, notes or guests.</li>
          <li>The names of your calendars, shown only to you, so you can choose which ones count.</li>
          <li>A separate &quot;Coucal&quot; calendar it creates, where plans you&apos;re going to are added.</li>
        </ul>
        <p className="mt-3 text-sm text-secondary">
          Full details are in the <Link href="/privacy" className="underline">privacy policy</Link>. You can
          delete your account at any time.
        </p>
      </Group>
    </main>
  );
}

// A white box on the gray page with a small heading above it, like the
// grouped lists in iPhone Settings.
function Group({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <section className="flex flex-col gap-2">
      <h2 className="px-4 text-sm text-secondary">{title}</h2>
      <div className="rounded-xl bg-surface p-4">{children}</div>
    </section>
  );
}
