# Alpha Round 3 family test

One shared session, about 15–20 minutes. Use a disposable group and test plans. Mark only observed results. Record the build, device, iOS version, appearance and any help needed.

## Before dinner

- [ ] Install the same latest Xcode build on each phone. Disconnect from Xcode, close Messages and reopen it. Use light mode on one phone and dark on another.
- [ ] Leave one tester signed out for onboarding. Confirm the others are connected. Record whether the Batch 2 availability API is deployed. Older servers retain existing plan colors.

## Together

- [ ] **Getting started, 3 min.** Have the signed-out tester connect Google Calendar, find Coucal in an existing chat and open it. Observe the blank composer, the illustrated plus and the Step 3 hint without coaching. Check one small screen or larger text size.
- [ ] **Groups, 2 min.** Start a disposable group. See whether the creator sends the draft invite. Verify the others understand what they share and can join. Check the existing-group picker and Back.
- [ ] **Calendar, 3 min.** Everyone find the same free time tomorrow. Check both sizes, swipes, vertical scrolling, date picker, Day/Week, member labels and busy shading. Check Today in the menu and the current-time line.
- [ ] **Proposal and RSVP, 4 min.** Create dinner. Change Starts and Ends and check the duration. Tap Create & Send once. Record automatic delivery or a draft before manually sending. Check one bubble, one plan and one organizer Google event. Tap the bubble. Have one person accept and another decline then accept. Reopen and check counts, overlay and Google sync.
- [ ] **Editing and repeats, 3 min.** Edit dinner time and location. Check the recipient’s update. Make a weekly test plan with an end date. Change one RSVP for one date and verify the next date is unchanged.
- [ ] **Cancel and undo, 3 min.** Cancel and undo dinner several times. Verify the undo screen stays visible, attendance returns and calendars have no duplicates. Cancel both test plans for cleanup. Check eventual removal. Leave the disposable group and reopen the chat to check for unintended rejoining.
- [ ] **Feedback, 1 min.** What took the most effort? What would you change before sharing with friends?

## Findings

The family liked the redesign and reported that the other checks went well.
Automatic sending worked on a phone. No delivery changes requested.

### Targeted retests before TestFlight

- [ ] **Overlapping plans.** One plan concealed another. Preserve access to every plan. Day now uses up to three lanes. Week and crowded Day columns use a plan count menu. Test identical starts, partial overlaps, three simultaneous plans and back-to-back plans in both presentation sizes.
- [ ] **Extension startup.** Annie couldn't open Coucal on the first attempt. Swiping away and reopening worked. Cause unknown. Verify the retry option after eight seconds of in-app loading. Repeat with Xcode detached, including after closing Messages. If it happens again, record the time, device, iOS version, what appeared and which app was dismissed. Capture logs before restarting if possible.
- [ ] **Google sync feedback.** Details now separate RSVP success from Google sync. With the updated API, a missing event ID triggers a warning. Verify a failed write preserves the RSVP without claiming success.
- [x] **Automatic send.** Confirmed on a physical phone after the simulator fell back to a draft.
- [ ] **Refresh.** Check the header refresh button with a long group name and confirm it preserves date and manual scroll position.

### Calendar visibility

Created and accepted plans appeared after enabling the other legacy Group Cal calendar. This case does not demonstrate a failed Google write. Consider showing the linked calendar name and visibility guidance. Preserve user calendar names.

Record the step, expected and actual result, device, time, and whether it repeats. For fixes, repeat the affected steps with the smallest set of phones needed. Carry unresolved technical checks forward from [Alpha 2](alpha-round-2.md).
