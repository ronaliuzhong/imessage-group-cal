# Coucal in Messages

Design checkpoint, December 29, 2026. These are design targets. Verify implementation separately. The [standalone onboarding direction](onboarding-design.md) is paused.

## Appearance

Use native controls, SF Pro with Dynamic Type, regular body text, thin separators and restrained corner radii. Keep fills flat and avoid decorative shadows. Use the [bird icon](../design/brand/icon.svg). Color values are starting points for device testing.

| Element | Light · Refined Chestnut | Dark · Revised Hybrid |
| --- | --- | --- |
| Surface and grid | Warm ivory and cream | Ink slate #192129 and slate #202B34 |
| Main actions and selection | Chestnut | Soft denim #96B3C9 with dark text |
| Day member accents, in order | Smoky blue #527580, chestnut #994925, ochre #C89340, ruby #9E3043 | Softer equivalents #7899A2, #B97959, #D6AD68, #B96876 |
| Week busy shading | Sand to chestnut | Walnut to golden tan |
| Default plan and current time | Denim and ruby | Denim and soft ruby |

Keep member colors consistent across appearances. Use translucent busy fills. Verify contrast and supplement color with labels and line styles. Revisit selectable themes after beta.

## Calendar

- Prioritize finding shared free time. Keep free space unshaded. Distinguish missing calendar data from free time. Defer green highlights and large-group Day heatmaps until beta feedback.
- Compact first row has group name, **+ Propose** and the ellipsis menu. Truncate long names before squeezing controls. Second row has arrows around the date and adjacent calendar glyph, with Day/Week on the right. Date and glyph open one graphical picker. Keep Today accessible and preserve the selected date across views.
- On initial opening today, place the horizontal now marker about 15–20% down the visible grid when possible. Keep manual scrolling, day swipes, tap to propose and hold-and-drag range selection. Avoid resetting scroll during refresh.
- Day has one column per member. Put a colored dot and first name above each column. Use initials when space runs out and keep full names accessible. No separate member legend. Span plans across the grid with attendance such as “3 going” when space permits. Solid for going, dashed for awaiting a response, muted with strikethrough for declined.
- Week has seven labeled columns, a circled current date and a now line confined to today. Show counts like “2 busy” when space permits. Give plan titles priority over counts. Keep hour labels on one line.
- Expanded view adds room for the Week legend, gesture hints, current availability and waiting members with **Send the invite again**. Try the compact header in expanded mode and verify that the main action stays easy to reach. Preserve expansion when returning from a plan.

## Plans

- Use a top toolbar with Cancel, New plan and Send. Prefer Create & Send if it fits. Keep actions reachable with the keyboard open. Put optional location below title.
- Replace Length with Starts and Ends date/time pickers. Default to an hour or use the selected range. Preserve duration when moving the start and validate the end. Show **End repeat** only for recurring plans. Keep custom intervals, weekdays and series ending never, on a date or after a count.
- Show availability and identify when it covers only the first occurrence. Explain automatic attendance and calendar sync.
- Details show Calendar back navigation, Edit where permitted, group, title, time and location. Keep Going and Can’t make it side by side with a checkmark for selection. Show sync status and attendance. Collapse Your color into a disclosure row with the current swatch and group default or override. Keep Cancel plan separate, red and restricted to authorized users. Preserve confirmation and undo.

## Groups and messages

- Use “See when you’re both free” for two people and “See when everyone’s free” for groups. Show **Start Coucal in this chat** and a prominent outlined **Link an existing group**. Keep the invitation hint. Use a native list with names, member counts and chevrons for linking.
- Keep Refresh, Leave group, Sign out and Delete account in the native menu. Preserve destructive confirmations.
- Keep native message bubbles and the bird icon. Named invites use “Join ARHY on Coucal” and “See when everyone’s free”. Keep the existing invitation copy for automatically named chats. Put RSVP beside the plan title and reserve the next line for date, time and recurrence. Keep live counts inside the extension.

## Device checks

Test both appearances, compact and expanded, with large text, long names, a busy week and overlapping plans. Check keyboard clearance, picker behavior, recurrence and RSVP updates. Verify actual Messages wrapping on sent and received bubbles. Mockups are illustrative.
