# Coucal onboarding design

December 29, 2026. The C1 layout is implemented for [Alpha 3](alpha-round-3.md).
The build uses Georgia for headings and Noteworthy for handwritten notes, with SF Pro
for instructions. Lora remains a candidate for the heading.

## What to reopen

Use the [vector wordmark](../design/brand/wordmark.svg) and
[icon](../design/brand/icon.svg) as the artwork sources.
Optional local references under `design/previews/` are excluded from version control.

- `onboarding/Coucal-Heading-Study.png` shows the preferred sign-in treatment in option C, bottom left.
- `onboarding/Coucal-Onboarding-C1-reference.png` shows the setup layout on the third phone. The sign-in paragraphs are outdated.
- `brand/Coucal-approved.png` shows the original logo reference.

## Shared direction

Warm ivory background, walnut headings, deep muted blue actions, clean
sans-serif instructions. Keep the handwritten logo at the upper left.
Use the small perched bird, red pen circles and handwritten blue annotations
to draw attention to the calendar or the control people need to find.
Keep the instructions unboxed. Leave out the large chat bubble graphic.

Lora Regular is the current heading preference. Try it on both screens
before settling on the size and weight. Use SF Pro Regular at 15 pt as
the body text starting point, with Dynamic Type. Exact blues remain open.

## Sign-in

**Let’s find a day.**

Show a hand-drawn week with the bird perched on its line and a circled
date. Randomly choose a note when the screen opens and keep it stable
while visible. Try “picnic?”, “coffee?”, “boba?” or “dinner?”.
Randomizing the date itself is undecided.

> Sync Google Calendars and propose plans in iMessage.

Keep “Your event details stay private.” above **Sign in with Google**,
with **Privacy policy** below. Check the final sync wording against
what users expect to share before release.

## After sign-in

Show “Calendar connected” only when connected. Keep a clear recovery path
for disconnected accounts. Working heading is **Let’s make plans.**

Illustrate the message field, with the bird perched on the right and a
handwritten “in Messages” pointing to the circled plus. Test whether people try
to tap the illustration itself.

1. Open a conversation in Messages.
2. Tap + beside the text field.
3. Select Coucal from the app list.

   *Scroll down or tap More if needed.*

Keep the smaller hint directly under Step 3, aligned with its text.
Keep **Open Messages** and **Account settings**. Observe whether users
can get to an existing chat when the button opens a blank composer.

## Device review

Check readability on a small phone and at larger text sizes in both appearances.
Verify the connected and disconnected paths and observe whether users find
the extension. See the [extension design notes](imessage-design.md).

## TestFlight onboarding feedback

Record whether the tester installed independently or followed an invitation,
and whether they signed in through the app or Messages. Ask after the first attempt.

- How useful were the onboarding screens? Which parts, if any, felt unnecessary?
- How did you find Coucal in Messages?
- Did you try tapping the illustration? What did you expect?
- Where would you prefer to sign in?
- What calendar information did you expect others to see?

Check that starting a group or resending sends exactly one invitation.
If sending fails, check for a draft in the original chat. If both delivery
methods fail, retry and verify the original group is reused.
