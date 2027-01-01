# Coucal roadmap

Coucal lets a group of friends see when they're all free, using everyone's
Google Calendar (free/busy only, never event details), and propose plans in
that free time.

## v1.0 checklist before external TestFlight

Based on the [family test report](docs/family-regression-2026-12-25.md).
Aim to give friends the same core experience planned for the App Store.
The estimates below describe implementation effort. Test the release build
on physical phones before checking off the corresponding behavior.

### Resolve or verify first

- [x] Restore vertical scrolling in day and week views, including full screen.
  Verify a swipe reaches all 24 hours, a tap picks a time and holding then
  dragging still selects a range.
- [ ] Open and reopen Coucal in Messages without Xcode attached. Investigate
  a reproducibly blank or stuck extension before beta.
- [ ] Confirm web cancellation, undo, restored RSVPs and eventual removal
  from both participants' Google calendars after a final cancellation.

### Small changes to include in the beta

- [ ] Explain how to find Coucal in an existing Messages conversation before
  opening Messages. Include the + button and More.
- [ ] Replace “Roommates” with “Group Chat Name”.
- [ ] Keep Cancel visible while proposing or editing, including with the keyboard open.
- [ ] Explain what the group can see before joining, including that deleting
  the app does not stop sharing. Explain upcoming RSVP removal before leaving.
- [x] Increase weekly availability contrast and make exact counts easier to read.
- [ ] Add a direct shortcut to Groups above the website calendar.
- [ ] Offer a share button and copy-link fallback after creating a plan online.
- [ ] Prepare an App Store button on invite and plan pages. Keep the web
  option available and hide the store button until the listing is live.

### Larger changes to target before inviting friends

- [x] Preserve the selected day through day/week switches. Test a round trip
  outside the current week and keep Today as the explicit reset.
- [ ] **Batch 3**—Restore the calendar’s previous presentation size when
  cancelling a proposal, returning from plan details or cancelling an edit.
  Avoid redundant compact requests. Preserve the selected date and day/week
  view where possible. Creating a plan should shrink the extension for sending.
- [ ] Make time and location changes clear in updated plan bubbles. Verify
  what recipients see in Messages before adding a second alert.
- [ ] Let members cancel plans and undo from iMessage. Reuse the server's
  permission and recurrence rules. Test single, following and all dates.
- [ ] Let members leave from iMessage with confirmation. Clear the local
  chat association and verify reopening the chat does not silently rejoin.
  Add a note beside Leave group in Batch 4. “Deleting Coucal doesn’t leave
  the group. Leave here to stop sharing your availability.”

### Follow-up work

#### UI design priorities

1. **iMessage extension.** Follow the [extension design decisions](docs/imessage-design.md),
   starting with the compact and expanded calendars. Implementation and device checks remain.
2. **Standalone onboarding (paused).** Resume from the [C1 design notes and
   mockups](docs/onboarding-design.md) when ready.
3. **Website.** Revisit visual consistency after the extension design settles.

#### Group calendar design

- [ ] **Day view for v1.** Keep individual columns. Align first names above
  each column and switch to initials when names no longer fit. Use the
  available width and text size to decide. Keep full names accessible.
- [ ] **After beta feedback.** If large groups are hard to scan, explore a
  combined Day view using the Week view gradient and counts such as
  “8 of 12 free”. Account for missing availability separately. Revisit
  highlighting shared free time only if users struggle to find it.

#### Post-beta calendar improvements

- [ ] Keep **Today** visible beside the date even when viewing the current
  day or week. Build 5 hides it in those views.
- [ ] Let users drag an existing Coucal plan to a new time on the calendar.
  Preserve the gestures for scrolling and selecting a new time range.

#### Product follow-up

- [ ] **Calendar navigation speed.** During beta, measure time to usable
  availability after swipes and arrow taps for new and previously viewed dates.
  Investigate immediately if the wrong date’s availability appears actionable.
- [x] **Jump to date (before TestFlight).** Tap the iMessage calendar heading
  to choose a date, then tap Go. Keep Today as a shortcut and preserve the
  selected day when switching views. Device checks are in the Alpha 2 plan.

- [ ] **Native deep linking for web-created plans (P2).** Explore Universal
  Links so a plan shared immediately after creation or from its web page
  opens in the installed iPhone app. Preserve the selected date for recurring
  plans and keep the web page as a fallback. Investigate separately whether
  a link can open the iMessage extension directly.

- [ ] **After beta testing: startup performance (Batch 6).** Review reports
  of slow launches. If the delay recurs, compare cold and repeat launches
  across devices and time the first visible screen and usable calendar separately.

- [ ] **Open Messages onboarding.** Keep the button during beta. On a physical
  iPhone it opened a blank message composer. Observe whether first-time users
  can dismiss it, find an existing chat and open Coucal without help. Record
  where they hesitate or need guidance, then revisit the button and instructions.
- [ ] Check first-time invitation behavior on a phone without Coucal once
  the App Store listing is reachable.
- [ ] Verify silent RSVPs on multiple iPhones once available. Batch 3 manual
  testing is currently in Xcode simulators. Both chat sizes are silent today.
  Decide whether one-to-one chats should notify the other person on RSVP
  while larger groups remain silent.
- [ ] Let people select several dates when responding to a recurring plan.
- [ ] Evaluate frequently used group shortcuts, swipe dismissal, the bird
  icon, Outlook demand and whether email notifications are useful.

## The group chat is the social graph

iMessage group chats already are the social graph Coucal needs.
**Whoever is in a given thread is who we show availability for.** There is
no separate "add friends" flow and no friend list.

- **Keep:** the backend engine (calendar sync, overlap calculation, event
  creation). It's the core either way.
- **Out of scope (not deferred):** a standalone app for browsing or switching
  between friends, with its own social features or personal profiles.
- **The web app** only needs to onboard people (connect Google Calendar) and
  support proposing plans and glancing at availability for the members of a
  specific group or plan.
- **"Who's free right now"** at-a-glance view: always for one group's
  members, never a global friend list.

## Long-term vision: one app, several faces

The end goal is **one native iOS app**, not separate builds. Every face uses
the same backend and is scoped to a group:

1. **An iMessage App Extension** (like GamePigeon). The main experience:
   availability and plans shown as an interactive bubble inside a group chat.
2. **A widget** (WidgetKit). A group's availability at a glance on the home
   or lock screen, e.g. "Sam is free until 3pm" or today's overlap.
3. **The app you open from the home screen.** Kept minimal: setup and
   whatever the other faces need. No friend browsing. Apple requires an app
   to carry the extension, but people don't have to open it: **signing in
   (connecting Google Calendar) happens right in the iMessage extension**,
   and the app and extension share the saved sign-in.

All of them are separate targets in **one Xcode project with one App Store
listing**. They share data through an **App Group**, so they all read the
same synced calendar data instead of each fetching its own.

## Phases

| Phase | What | Status |
|---|---|---|
| 1 | **Web app**: the real engine, plus onboarding and group planning in a browser | Live on Vercel |
| 2 | **iMessage App Extension**: native Swift, same backend | Not started |
| 3 | **Widget + minimal home-screen app**: same backend again | Not started |

## Known limitations (for onboarding design later)

- Someone's availability only shows up if they've connected Google Calendar
  at least once.
- Once Phase 2 exists, only people with the app installed see the
  interactive bubble. Android users and anyone who hasn't installed it see
  a fallback (text and a link) instead.
- So the feature's value in each group depends on how many members finish
  setup. Onboarding should be designed with this in mind.

## Links now, bubbles in Phase 2

In Phase 1, people copy group invite links and plan links from the website
and paste them into the group chat, because there's no extension yet. In
Phase 2 the extension replaces this:

- Proposing a plan drops an interactive bubble into the chat; people answer
  Going / Can't make it right in the bubble.
- An invite bubble checks current memberships on the server because a saved
  chat association can outlive membership. Existing members go straight to
  the calendar. Everyone else reviews what they’ll share and taps Join group.
  Opening a plan or dismissing an invite does not grant membership.
- Each bubble carries a web link behind it. Anyone without the app
  (including Android) gets that link, which opens today's plan and join
  pages. So those pages stay, as the fallback.

## iMessage extension: "Waiting for..." section

The overlap/glance view in the iMessage extension includes a **"Waiting
for..."** list of group members whose availability is missing:

- (a) in the thread but haven't installed the app, or
- (b) have the app but haven't connected Google Calendar yet.

Incomplete data is shown openly, so whoever is looking can see who's
missing and nudge them, instead of the overlap being silently wrong.

**To check when building Phase 2:** Apple doesn't tell iMessage extensions
who is in a chat. It gives anonymous IDs, not names or phone numbers.
- (b) works fully: once someone opens the extension, their ID can be linked
  to their Coucal account.
- (a) may only be possible as a count ("2 people haven't set up Coucal")
  in the extension's own screens. Message bubbles can show a participant's
  name using their ID, which may let the bubble name them. Work this out
  early in Phase 2.

The web app already does a version of (b): the group page lists members
whose calendar isn't connected.

### Phase 1 follow-ups

- Calendar drag: scroll the calendar while dragging near its top or bottom
  edge, and add handles to adjust a picked time range.

## Testing plan

**Build 5 · December 31, 2026.** Internal regression tests are passing so
far. The two calendar improvements above are deferred until after beta.

Decided 2026-09-26: **skip a separate web test** and go straight to building
and testing the iMessage extension. It's the real product, and it runs on
the same engine, so the engine gets tested along the way.

1. **Google access** (done): the Google app is in production, so testers
   don't need to be added to a list (see below).
2. **Build Phase 2**, testing in three steps: the iPhone simulator on the
   Mac (its Messages app has pretend chat participants), then your own
   iPhone, then friends through **TestFlight** (Apple's beta testing; up to
   10,000 testers). Needs Xcode (free) and, for your own phone with all
   features and for TestFlight, an Apple Developer account ($99/year).

The native apps sign in with the same Google project as the website, so its
production status covers them too.

## Phase 2 plan

1. **Setup:** install Xcode; later, the Apple Developer account.
2. **Backend for apps** (this repo): app-friendly endpoints (group
   availability, create plan, RSVP, ...) reusing the existing logic, plus a
   sign-in that gives the app a key the server recognizes. Try out sign-in
   first: iMessage extensions are limited in what they can open, so the
   likely approach is signing in inside the minimal home-screen app and
   sharing the login with the extension through the App Group.
3. **Extension:** compact view (glance, "Waiting for...", Propose), expanded
   view (week calendar, plan details), interactive bubble that opens
   current attendance, thread = group via the bubble, and a web fallback link.
4. **Testing:** simulator → own iPhone → TestFlight.

## Google access

Status, confirmed 2026-12-25: **In production** (Google Auth Platform →
Audience).

- **Anyone with a Google account can connect.** There's no test user list,
  and connections no longer expire every 7 days. Some work or school accounts
  may still be blocked by their administrators.
- **Our permissions are non-sensitive** in Google's console, so they need no
  demo video or written reasons, and the 100-user cap doesn't apply.
- **One Google project covers the web and native apps.**
- **Before adding a Google permission**, check how the console classifies it.
  A sensitive or restricted one needs Google's review first.
- **Brand verification** is separate: it covers showing the app name and logo
  on the sign-in screen, not who can sign in. Check its status in the
  Verification Center. Changing the name or logo can mean another check.
- Anyone who connected during Testing mode may need to sign in once more.

## What this means for Phase 1

- Phases 2 and 3 reuse this backend, so keep logic on the server and shaped
  like an API a native app could call, not tied to the web pages.
- Plans are added to Google Calendar automatically when someone taps Going,
  so the iMessage extension never has to send people out of Messages.

## Future idea: public events (from inSession)

Added 2026-11-16. Sharing plan revised 2026-12-28. Planned for after v1.
Implementation has not started.

A group plan invites everyone up front. A public event says “I'm studying
from 4–8 PM anyway. Ask if you want to join.” Here, **public** means visible
to people who share a group where the owner has sharing enabled. Events stay
private unless the owner explicitly makes that event public.

### First release (Option A)—All groups where the owner shares availability

- Create the event in Coucal. Keep the existing Google Calendar permissions
  and continue to read only free/busy information from personal calendars.
- Before publishing, make the audience clear, even when starting from a
  single chat. For example, “Members of the 3 groups where you share
  availability can see this event and request to join.”
- Show open events on existing group calendars, including one-on-one groups.
  Skip groups where the owner has paused sharing.
- Anyone who can see the open event through a group can request to join. The owner
  approves or declines each request. After each approval, the owner decides
  whether to keep the event open or close it across all groups.
- When closed, the owner and approved participants keep access. Everyone
  else who can see the owner's availability sees only “busy” and cannot
  request to join.

**How visibility works.** Store the event once with its owner's user ID.
For a group calendar, verify the viewer belongs to the group, then use
`GroupMember` to find open events owned by members sharing in that group.
Membership and sharing changes update the audience automatically. When
someone requests to join, the server must verify that they still share at
least one group where the owner shares availability. Keep one request per user and
event, even when they share several groups with the owner. Edits and
approvals apply to the same event, with one calendar entry per attendee.

### Later (Option B)—Select specific groups

Explore letting the owner limit an event to selected groups. Test how to
make that choice convenient and easy to understand before settling on a
design. Keep event ownership independent of the audience.

### Open questions

- Should a requester be able to suggest closing the event after approval?
  The owner has the final say.
- Where should requests and approvals appear—in Coucal, in a group chat
  bubble, in a notification, or some combination?
- Before Option A launches, decide whose names and attendance each group
  can see. Avoid revealing identities across groups by default.

## Future feature alongside public events—Pause availability sharing

Defer this until after v1. Let someone pause and resume free/busy sharing
for a particular group without leaving it or losing RSVPs. For example,
someone could pause sharing with classmates while still sharing with family.

- Show “Not sharing” in the affected group. Exclude paused members from
  availability counts and suggestions so missing data never implies free time.
- Enforce the pause on the server for both the website and iMessage. Do not
  fetch or return that person's private busy blocks for the paused group.
- Store the setting per membership (for example, `GroupMember.sharingEnabled`).
  Pausing hides the owner's existing and future public events from that
  group's calendar and prevents requests through that group. Explain this
  before confirmation. Existing RSVPs and approved participation stay intact.
- Test overlapping groups. If two people share Family and Roommates and the
  owner pauses Family, the other person can still see the event and request
  to join through Roommates. Pausing both removes that access.
- Decide whether to offer timed pauses alongside manual resume. Test two
  groups with different settings and verify that resuming restores visibility.
