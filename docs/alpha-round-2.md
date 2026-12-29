# Coucal v1.0 · Alpha round 2

Candidate branch `pre-beta-improvements` through `e9c333f`. This is a test plan. Check boxes only after observing the result on the candidate build.

| Batch | Commit | Evidence reported so far |
|---|---|---|
| Calendar | 4c5713c | Device checks passed for scrolling, gestures, date preservation and contrast. |
| Onboarding and privacy | 3a48142 | Partial device checks. Observe someone new to Coucal. |
| Plan management | 3918edc | Automated and simulator checks. Recipient behavior and Google sync remain open. |
| Group management | a8564a8 | Preliminary simulator checks for leaving and deleting a group. |
| Website | e9c333f | Build, automated and simulated sharing checks. Test in iPhone Safari. |

## Family usability findings

The family ran a shortened session. The notes do not establish which build
was installed or whether the remaining regression checks passed.

| Priority | Observation | Next check or proposed change |
|---|---|---|
| Before external beta | Undo was usable once in four cancellation attempts. Twice the screen never appeared and once it disappeared after about a second. | Reproduce on a phone. Trace screen changes during the chat update. Verify restoration separately in Coucal and both attendees’ calendars. |
| Before external beta | Both parents missed the Send step in Messages. | Test an explicit “Create & Send” action with a clear fallback if sending fails. Verify exactly one plan and one bubble. |
| Before external beta | The uninstall warning in the Leave Group dialog made it unclear whether leaving stops sharing. | Lead with what leaving does. Keep uninstall guidance in onboarding and help. Preserve the last-member deletion warning. |
| Follow-up | One participant suggested better colors or selectable palettes. | Ask which availability states are hard to distinguish before adding settings. |

**Follow-up during device testing.** “Link to an existing group” uses
footnote text and may be easy to miss. Try a full-size secondary button
below the main action. Check whether returning users can link a chat
without creating a duplicate group or needing guidance.

**Proposal delivery, Dec 29, 2026.** Automatic sending worked on the tester’s
phone before the calendar redesign. During Batch 2 simulator testing, Create
& Send left the plan in the Messages composer for manual sending. The draft
fallback worked. The cause of the automatic send failure is unknown.

- [ ] Retest Batch 2 on a physical phone. Tap Create & Send once and check
  whether the recipient gets one bubble without another tap. If a draft
  appears, record it before sending manually. Verify one plan and one
  organizer calendar event either way.

**Calendar navigation.** Swiping and tapping the arrows both felt slow on
device. No timings yet. A tester suggested jumping directly to a distant date.

## Setup

Record iOS versions, device models, build number, install method and deployed backend revision. Use two or three separate accounts, a disposable group and clearly named test plans. Keep an unrelated group for comparison. Confirm the backend serving the phones includes the new membership, join, cancellation and undo routes. A local commit alone does not update coucal.app.

## Device session before inviting friends

- [ ] In compact and expanded views, tap the calendar heading. Verify the month grid opens expanded and weekends are easy to identify. Choose a date next year and cancel. Check that both Cancel and Go restore the original size. Verify the original date remains. Repeat and tap Go. Check the date, year and availability, then use Today to return.
- [ ] In Week, jump to a future week, then choose a different day within that week. Switch to Day and verify the last chosen date. Check that past dates are unavailable.

- [ ] Install on a phone with Messages closed and reopen twice without Xcode. Check the extension appears and loads. Repeat with Messages open on another device.
- [ ] Have a new user sign in, find Coucal and join via an invite without coaching. Observe the empty composer. Verify declining the invitation leaves them outside the group until they explicitly confirm.
- [ ] Check overlapping busy times against Google. Verify group members cannot see personal titles, notes or locations. Recheck day/week switching, scrolling and long press.
- [ ] In Day and Week, swipe left on the calendar to advance one day or week and right to return. Compare with the arrows. Verify swiping right stops at today or the current week.
- [ ] Time a new date and a return visit until availability is usable. During loading, check whether the new date shows the previous date’s busy blocks or allows a proposal based on stale availability.
- [ ] In compact and expanded views, check vertical scrolling, diagonal scrolling, tapping a time, and holding and dragging to select a range. None should change dates.
- [ ] Propose dinner. Tap Create & Send once. Verify one plan, one bubble received without a second tap, and one organizer Google event. If automatic sending fails, verify the calendar returns with the draft in the Messages composer and no extra prompt. If insertion also fails, retry the saved invitation without creating another plan. Test exiting details, proposals and edits from both presentation sizes, including with the keyboard visible.
- [ ] Have a recipient accept, decline and accept again. Check calendar event counts of 1, 0, 1. Verify no RSVP alert or extra bubble in group and one-to-one chats. Reopen an older bubble to see current attendance.
- [ ] Change time and location. On the recipient phone, record the actual alert and bubble text. Check that Google reflects the new details without duplicates.
- [ ] Cancel with two attendees. Check both calendars and the recipient's message. Undo within two minutes and verify attendance, restoration message and one event per attendee. Repeat without undo and check removal after expiry. Check the web flow too.
- [ ] Use separate disposable recurring series to cancel one date, this and following, and all dates. Verify affected and unaffected dates on both calendars.
- [ ] Leave from iMessage. Confirm sharing stops, upcoming responses and events disappear for the departing member, and other members and unrelated groups are unaffected. Reopen the chat without tapping an invite and confirm no automatic rejoin. Check the deletion warning before the last member leaves the disposable group.
- [ ] In Safari find Groups, create and share a plan through Messages, copy the link and check a specific recurring date. Verify web fallback on a device without Coucal. Keep the store prompt hidden until the listing is live.

## Internal TestFlight before external invitations

- [ ] Repeat extension discovery and launch on a fresh TestFlight install. Test updating an existing install when a second build is available. Record any untested case.
- [ ] If the extension disappears or goes blank, capture device logs, time, install method and Messages state before restarting Messages. Two simulator failures showed PlugInKit Code 4, UUID not found. The physical-device cause is unknown.
- [ ] Retest sign-in, group sharing, an RSVP and cancellation against the deployed backend.

Hold external invitations for repeatable launch failures, unintended sharing, lost data or incorrect calendar changes. Google deletion is best-effort without durable retries. Record any missed cleanup even if a later refresh succeeds.

## Beta feedback and follow-up

Ask whether the Open Messages button helped, whether one-to-one RSVPs should notify, and whether sharing routines feels comfortable. Keep performance profiling, native deep links, multi-date responses, durable calendar cleanup and per-group privacy controls on the follow-up list. See [roadmap](../ROADMAP.md) and [first family session](family-regression-2026-12-25.md).
