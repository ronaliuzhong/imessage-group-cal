# Coucal v1.0 family regression report

December 25, 2026 · Three family members on physical iPhones · iMessage and Safari

Alice organized the group, Bob accepted plans, and Charlie declined and then changed her answer. These are role names. Device models, iOS versions and exact build numbers were not recorded.

**Prepare TestFlight** while checking calendar scrolling, extension startup and cancellation. No confirmed release blocker emerged from this session. The clearest usability issue was finding Coucal inside Messages.

## What happened

Results summarize participant notes. A checklist item alone does not count as a recorded pass.

| Test | Result | Evidence and gaps |
|---|---|---|
| 1. Onboarding and sign-in | Passed with friction | Sign-in worked. Two testers struggled to find the extension. |
| 2. Create and join a group | Passed | The organizer and both invitees got into the same group. |
| 3. Availability and privacy | Passed with friction | No incorrect times or exposed private event details reported. Weekly cells made exact counts hard to read. See the separate privacy concern below. |
| 4. Create a plan | Worked in later tests | A dinner plan was available to RSVP to and edit. No separate result recorded for the initial organizer calendar entry. |
| 5. RSVP and Google sync | Passed | Changing attendance worked. No duplicate events reported. |
| 6. Edit, cancel and undo | Partial | Moving dinner from 7 to 8 PM worked. Updates reached recipients without explaining the change. Cancellation, undo and final removal need verification. |
| 7. Recurring plans | Passed | Weekly series and individual responses worked. Choosing several dates was cumbersome. |
| 8. Website and iMessage | Passed with friction | Web-created plans appeared in the extension without a chat message. Groups were hard to find below the web calendar. |
| 9. Leave and rejoin | Partial | Rejoining worked. Previous attendance did not return. Sign-out and post-leave access checks were not individually recorded. |

## Before inviting independent testers

- [x] **Vertical scrolling.** Record the device, iOS version, day or week view, and compact or expanded size. Try a quick vertical swipe on empty time and on a plan. Check whether early and late hours are reachable and whether a long press still selects a range. Treat unreachable times as a blocker.
- [ ] **Launch check.** Open and reopen Coucal through Messages with Xcode disconnected. Treat a repeatable blank or stuck panel as a blocker. Defer performance timing until after beta testing.
- [ ] **Cancellation and undo.** On coucal.app, open a disposable plan with two attendees, choose Edit, then Cancel this plan. Immediately undo. Confirm the plan and RSVPs return on both phones, with one Google entry each. Cancel again, let Undo expire and confirm removal on both calendars. Check an individual recurring date separately.
- [ ] **Membership.** Have one member leave on the website. Confirm they lose group availability access while the others retain it. Sign out and back in, rejoin, and verify upcoming RSVPs stay cleared until the person responds again.
- [ ] **Creation.** Confirm the organizer is marked Going automatically and gets exactly one Google event.

## December 26 follow-up

All Batch 1 physical-device checks passed, including compact and expanded
scrolling, time and range selection, plan taps, date navigation, Today and
weekly availability in light and dark mode.

**Reopened after a second Xcode install.** Twice on December 26, Coucal
was missing from the Messages app drawer until Messages was closed and
reopened. It was enabled in Settings during the first incident. Restarting
Messages is a workaround. The cause and impact on TestFlight remain unknown.

- [ ] Compare first install and update with Messages already running and
  closed. Check the + menu in an existing iMessage chat before using Open
  Messages. Repeat on TestFlight. Record iOS version, build and time.
- [ ] If missing, check Settings and capture device Console logs for
  GroupCalMessages and com.ronaliuzhong.groupcal.messages before restarting
  Messages. Check whether the extension failed to launch or never launched.

## Suggested priorities

These are proposed priorities, not commitments. Promote any confirmed privacy leak, data loss or broken core workflow to P0 before external testing.

### P1 · Address before public release

- **Finding Coucal.** Near Open Messages, explain “Open a conversation, tap +, then choose Coucal under More.” Opening an empty chat left testers unsure what to do.
- **Calendar navigation.** Preserve the selected date when switching from day to week. Test with a date outside the current week. The current [setSpan implementation](../ios/GroupCalMessages/ChatModel.swift) resets the offset to zero.
- **Exiting a proposal.** Make the existing cancel action easy to find. Check a visible Back or Cancel control with the keyboard open and in compact view. Consider swipe dismissal.
- **Plan edits.** Make the existing update explain the change, for example “Dinner moved from 7 PM to 8 PM.” Check the notification, current bubble and previous bubble summary separately before adding another notification.
- **Availability expectations.** Explain what group members can infer before someone joins. A clear calendar can invite pressure to meet. Test “No calendar conflicts” versus “Free” and explain that availability is not a commitment.

### P2 · Improvements to evaluate with beta testers

- Make weekly availability easier to read. Try stronger contrast plus a tap for exact counts. Compare the day view’s separate sections with the week view’s busy/free labels.
- Change the group name placeholder from “Roommates” to “e.g. Roommates” or remove it.
- Make Groups accessible above the fold on the website.
- Add cancellation inside iMessage, including recurring scopes and confirmation. Consider an interim link to the web edit screen.
- Add a way to leave a group from iMessage. Explain that rejoining does not restore prior attendance.
- Let people browse dates in a recurring series and answer several without visiting the website.
- Make the bird more recognizable in the app icon.

### Decisions to test before implementation

- **RSVP messages.** Try keeping group chats quiet while still showing updated attendance. In one-to-one chats, testers wanted confirmation of accept/decline. Verify what Messages supports before promising silent updates.
- **Edit notifications.** Decide whether to offer “Notify group” after testing clearer change summaries. Avoid redundant alerts.
- **Web proposals.** Decide whether users need a Share to Messages prompt after creating a plan online. Calendar visibility and posting to a conversation are separate actions.
- **Privacy controls.** Ask whether participants want coarser time blocks or sharing hours even when titles and locations remain hidden.

## Behavior at the December 25 test

Cancellation and leaving a group were web-only at the time. [Leaving a group](../src/lib/group-membership.ts) clears responses for upcoming plans. Rejoining does not restore them. This matches the observation and is distinct from a synchronization failure.

## Batch 3 verification

**Testing in progress.** Current manual checks are running in Xcode
simulators. Multiple physical iPhones are unavailable for testing right
now. Recipient delivery, alerts and cross-device sync remain unverified.

**Open decision.** RSVPs are currently silent in both one-to-one and larger
chats. After testing both, decide whether a one-to-one RSVP should notify
the other person while larger groups stay quiet.

### Changes

- Added native cancellation with confirmation, recurring scopes and timed undo.
- Preserved calendar and plan sizes on return. Creating a proposal shrinks
  the extension so the sender can send the draft.
- Added automatic chat updates for edits, cancellations and restorations,
  with a manual draft fallback if Messages rejects the send.
- Made RSVPs silent from both bubbles and calendars. New proposal bubbles
  show View RSVPs. Reopening a bubble fetches current attendance.

### Simulator checks in progress

- [ ] From compact and expanded modes, select a future date in Day and Week.
  Cancel a proposal, open a plan, cancel an edit and return to the calendar.
  Verify the previous size, date and view at each step.
- [ ] Create a plan from both sizes. Verify compact mode, the draft bubble,
  View RSVPs and the Send button.
- [ ] Choose Keep plan and verify nothing changes. Confirm guests cannot
  cancel. Cancel a single plan, undo and check restored RSVPs. Repeat and
  let the two-minute window expire.
- [ ] On separate series, cancel a moved date, this and following dates
  and all dates. Check unaffected dates and undo each change. Verify an old
  bubble for a cancelled date cannot change another occurrence.
- [ ] RSVP and change the answer from both the calendar and a bubble.
  Check that no message or draft appears. Reopen and check names and counts.

### Physical iPhone checks pending

Phone builds use coucal.app. Test cancellation and undo after the new
server routes are live. Use disposable plans and separate accounts.

- [ ] Repeat the navigation and proposal checks in Messages on a phone.
- [ ] In a one-to-one chat and a larger group, verify that RSVPs and changed
  answers produce no recipient bubble or alert. Reopen the original bubble
  on another phone and check attendance. Record preferences for each chat size.
- [ ] Edit time and location together from a bubble and from the calendar.
  Check for one clear update per save and none on an unchanged save.
- [ ] Cancel and undo from both entry points. Verify the recipient sees the
  right date, scope and status. If sending fails, check Add update to message
  inserts a single draft and reveals the Send button.
- [ ] Verify cancellation removes the affected events from both attendees’
  Google calendars. Undo and verify RSVPs and events return without duplicates.

### Implementation notes

The native cancellation and undo routes use the website's permission checks,
snapshots and calendar sync. The original occurrence identifies a moved date.
The cancellation screen keeps the undo receipt in memory until dismissed.
The server enforces ownership, single use and the two-minute deadline.

Calendar and edit return sizes are independent because opening a plan can
expand a compact calendar. A direct bubble launch without a saved calendar
size leaves Messages in its current presentation. Edits, cancellations and undo
attempt one automatic bubble update after the server confirms the change.
They reuse the selected session or start one from the calendar. If Messages
rejects the send, offer a manual draft. This avoids leaving a cancellation
draft in the composer automatically when the user might choose Undo.

## Batch 4 verification

The calendar’s ••• menu now includes Leave group. This leaves the Coucal
group only. It does not remove anyone from the Messages conversation.
Both clients use the same server operation. Membership and upcoming RSVPs
are removed together. Google Calendar cleanup happens after commit and is
best effort. A failed Google deletion has no durable retry queue.

### Simulator and website checks

- [ ] In compact and expanded mode, choose Leave group, then Stay in group.
  Verify the calendar, upcoming plans and RSVPs are unchanged.
- [ ] Leave a disposable group. Reopen the chat and sign out and back in.
  Verify no availability is visible and the group is absent from Link to an
  existing group. Check an unrelated chat still opens its own calendar.
- [ ] Open an old invite. Choose Not now, then verify membership stays absent.
  Explicitly rejoin and check that upcoming RSVPs remain cleared. Opening a
  shared plan as a guest must not rejoin the group.
- [ ] Test leaving on the website and reopening the extension. Verify the
  remaining members keep their plans and access. Check the last-member
  deletion warning in a disposable group and verify its old invite expires.

### Physical iPhones pending

After the membership endpoint is deployed, check two accounts on different
phones. Confirm availability sharing stops, upcoming series and individual
Google events disappear for the departing member, and the remaining member’s
events stay intact. Check that no message is sent to the chat on departure.

## Batch 5 website verification

- [ ] On a phone, use Groups beside Your week to reach the group list or
  create a first group. Open a group and follow Your groups back to the list.
  Check that desktop still shows the list alongside the calendar.
- [ ] Create a plan in Safari. Verify no share sheet opens until you tap
  Share plan. Choose Messages and check the draft link. Cancel sharing and
  verify the plan remains available and the clipboard stays unchanged.
- [ ] Use Copy link in a browser without system sharing. If clipboard access
  is blocked, check the link is selected for manual copying.
- [ ] Share a later occurrence of a repeating plan. Open the link while
  signed out and verify signing in to RSVP preserves the selected date.
- [ ] Open valid invite and plan links on iPhone. Verify the web actions
  remain available above the iMessage note. Check Android and desktop
  omit the note. Invalid links and cancelled plans should show no promotion.

### App Store release

Leave `COUCAL_APP_STORE_URL` unset during testing. Once Coucal is publicly
available, set it to the verified HTTPS listing URL on apps.apple.com
without tracking parameters. Verify the destination on an iPhone before
announcing it. The app prompt reads this setting on the server and renders
a download link only for a direct listing URL. It never redirects visitors.
