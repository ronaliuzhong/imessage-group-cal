# Coucal onboarding design

Checkpoint, December 29, 2026. Design exploration is paused. The local app
already has an earlier branded layout. The C1 design below is a proposal.
Review a combined mockup before making further UI changes.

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
handwritten “tap +” pointing to the circled plus. Test whether people try
to tap the illustration itself.

1. Open a conversation in Messages.
2. Tap + beside the text field.
3. Select Coucal from the app list.

   *Scroll down or tap More if needed.*

Keep the smaller hint directly under Step 3, aligned with its text.
Keep **Open Messages** and **Account settings**. Observe whether users
can get to an existing chat when the button opens a blank composer.

## When we return

Combine the latest copy and typography with both C1 illustrations. Check
readability on a small phone and at larger text sizes. Review the mockup
together before implementing. The next design priority is the iMessage
extension. See the [extension design notes](imessage-design.md). Web polish can follow later.
