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
- [ ] **Startup.** With Xcode disconnected, time a cold launch and two repeat launches through Messages. Note time to first visible UI and time to usable calendar separately. The earlier blank panel later opened successfully. Treat a repeatable blank or stuck panel as a blocker.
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

## Current behavior confirmed in code

Cancellation and leaving a group are web-only today. [Leaving a group](../src/app/actions.ts) clears responses for upcoming plans. Rejoining does not restore them. This matches the observation and is distinct from a synchronization failure.
