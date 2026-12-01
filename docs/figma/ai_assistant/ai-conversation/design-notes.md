# AI Conversation — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:6461
Frame: AI Conversation (390×1179)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/AI Conversation.png" (780×2358); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `ai_assistant/presentation/screens/ai_conversation_screen.dart` (route `ai-chat`)

## Layout (Observed; sizes Estimated)

1. Header (≈ 171): "← Back" + "NutriVision AI" (right), **"Let's talk dinner."**, "AI assistant · Ideas that fit your day".
2. AI bubble (white, radius ≈ 24): "💬 NUTRIVISION AI" caps label, greeting text 15, chip "🛡 Flexitarian · No peanuts" (softGreen).
3. "TRY ASKING" caps + suggestion chips (yellow): "What's for dinner?", "Hit my protein goal", "Meal ideas with salmon".
4. Centered meta "Today · Based on your latest food log".
5. User bubble (softGreen, right-aligned, ≈ 284 wide): "YOU" + question.
6. AI bubble with answer + muted note.
7. AI suggestion card (same as Home / View In Diary).
8. Composer: white pill input "Could you suggest another dinner?" + lime send circle (↑); disclaimer "AI can make mistakes…".

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #FFFFFF | AI bubbles, composer | `Colors.white` |
| #E1E8D6 | user bubble | `AppColors.softGreen` |
| #F1E6B9 | suggestion chips | `AppColors.yellow` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |
| Bubble text | 15 Regular | `font(15)` |
| Caps label | 12 ExtraBold caps | `font(12)` |

## Assets

Suggestion photo.

## States, interactions and feedback

Sending/typing, AI failure, offline, unsafe-answer states needed (AGENTS.md AI rules).

## Accessibility

Messages as a list with sender labels; send button labelled.

## Open questions

None.
