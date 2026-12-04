# AI Conversation Test Plan

## Scope

Presentation alignment of `AiConversationScreen` (route `ai-chat`,
`/discover/ai-chat`) with Figma frame `206:6461` "AI Conversation" (see
`docs/figma/ai_assistant/ai-conversation/design-notes.md`).

The assistant is **local and rule-based** (`InMemoryAiAssistantRepository`);
no AI model, Gemini or network call is involved. The UI keeps the Figma
"NutriVision AI" branding and its disclaimer, and makes no other claims.

Changes:

- New `ai_assistant/presentation/widgets/ai_conversation_widgets.dart`:
  `AiCapsLabel`, `AiAssistantBubble`, `AiUserBubble`, `AiProfileChip`,
  `AiPromptSuggestions`, `AiConversationMeta`, `AiReplyPendingBubble`,
  `AiStatusMessage`, `AiComposer`.
- `ai_conversation_screen.dart` rewritten (thin; renders and dispatches).
- Shared, compatible: `AppFlowHeader.trailingLabel` (meals) for "NutriVision
  AI"; `AppMealSuggestionCard.onRefresh` / `refreshLabel` (meals) for the lime
  "suggest another" circle — View In Diary is unchanged (no refresh).
- `AiAssistantBloc`: user-safe errors ("Couldn’t load your conversation. Try
  again.", "Couldn’t get a reply. Try again.") instead of exception text.
- `InMemoryAiAssistantRepository`: prompts with "another"/"different" pick a
  recipe not suggested before (falls back to one other than the last), so
  "Suggest another" and the Figma composer question work.

Decisions (2026-11-29):

- Prompts follow Figma: "What's for dinner?", "Hit my protein goal", "Meal
  ideas with salmon" (the hydration prompt was dropped; typing still works).
- The assistant's suggestion shows as the shared AI suggestion card (tap
  opens the recipe; "Add to diary" logs it to the slot the user asked about,
  with the saved-meal sheet; the newest card also offers "Suggest another").
- "New chat" moved from the header (Figma shows "NutriVision AI" there) to a
  "Start a new chat" link under the conversation; its toast was removed.
- The answer note ("This idea uses your saved preferences and allergy
  settings…") is shown under replies that carry a suggestion.
- Load failure shows inline with "Try again"; a failed reply shows an error
  toast. Offline/unsafe-answer states do not apply to the local assistant and
  wait for a real backend.

## Verification Cases

1. Before a chat: header ("Back", "NutriVision AI", title, subtitle), intro
   bubble with the profile chip, "TRY ASKING" chips, composer hint, send
   button label and disclaimer; no "YOU" bubble or "Start a new chat".
2. A prompt chip sends it: "YOU" bubble, meta line, assistant reply with the
   note, suggestion card ("AI suggestion", "For dinner", "Add to diary",
   "Suggest another dinner"), "Start a new chat".
3. Typing and sending clears the field; an empty message is not sent.
4. "Suggest another" asks for and gets a different recipe; only the newest
   card offers it.
5. "Add to diary" saves the recipe to Dinner and shows the saved sheet.
6. The suggestion card opens recipe details with the recipe id.
7. "Start a new chat" clears the conversation without a toast.
8. A failed reply shows "Couldn’t get a reply. Try again." (no exception
   text) and re-enables sending.
9. A failed load shows "Couldn’t load your conversation" with "Try again",
   which recovers.
10. "Back" returns to the previous screen.
11. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3,
    before and after a reply.
12. Accessibility: bubbles are labelled by sender; chips say "Ask: …"; the
    send and refresh buttons are labelled; the reply-pending bubble is a live
    region.

## Executable Proof

- [`test/features/ai_conversation_screen_test.dart`](../../../test/features/ai_conversation_screen_test.dart)
  covers cases 1–11.
- [`test/features/full_figma_flow_test.dart`](../../../test/features/full_figma_flow_test.dart)
  covers Discover → Chat with AI → suggestion → Recipe Details.
- Visual comparison: local renders in
  `build/visual_review/ai_assistant/ai-conversation/after/`.

## Chat messages in any language (2026-12-02, owner request)

Messages are no longer assumed to be English (the owner writes Arabic) or
plain text (Gemini replies use light markdown). Layout, colors, and texts of
the Figma frame are unchanged.

- `AiMessageText` (in `ai_conversation_widgets.dart`) shows each bubble's text
  with the direction of its first strong character (Arabic right to left,
  aligned to the start); the composer follows what is being typed. Labels
  ("YOU", "NUTRIVISION AI") stay left to right.
- Assistant replies are formatted: `**bold**` becomes bold, `*`, `-`, and `•`
  lines become bullets, and `#` headings become bold lines; the raw marks are
  not shown. The user's own message is shown exactly as typed.
- The local reply says "I can't answer that right now…" (with the day's kcal)
  for a message it cannot read, such as Arabic while the AI service is
  unavailable. Messages about calories, targets, progress, and the like still
  get the day summary; water and recipe questions are unchanged.

Executable tests: `test/features/ai_chat_bubbles_test.dart` (8 cases; against
the previous widgets and local reply, 5 fail and 3 guard the unchanged
behavior).

Manual check: send an Arabic and an English message; each bubble reads in its
own direction; a Gemini reply with bullets shows bullets with no `*` or `**`.

## Chat layout and reopening (owner request, 2026-12-03)

- The user's message is a green bubble on the right with cream text, no
  "You" label; it hugs short messages (up to 78 % of the width).
- The assistant's reply is a light grey (`AppColors.chatGrey`) bubble on the
  left (up to 88 %), no "NutriVision AI" label.
- While a reply is prepared, a small grey bubble on the left shows three
  dots that rise in turn (`AiTypingDots`, still when animations are off),
  then the reply replaces it.
- Opening the chat again lands on the latest message; a new chat still starts
  at its suggestions.

Executable tests: `test/features/ai_conversation_screen_test.dart`, group
chat layout (bubble colours and sides, the typing bubble, reopening at the
latest message; all failed first).

## Closing a gap (owner request, 2026-12-03)

Asked to close a gap ("I ate 118 of 220 g protein"), the assistant had only
the remaining calories and protein. The app now also sends today's consumed
and remaining carbs and fat (`consumedCarbs`, `remainingCarbs`, `consumedFat`,
`remainingFat`, only with "AI context" on), the `ai-chat` function keeps them,
and its prompt asks for a meal (or a meal and a snack) whose protein comes
close to the remaining amount while carbs and fat stay within what remains,
stating the totals and how much of the gap they close. Needs the owner to
redeploy `ai-chat`.

Executable tests: `test/features/ai_remote_chat_test.dart` (the request
carries the carbs and fat) and `backend/supabase/functions/ai-chat/logic_test.ts`
(the keys are kept, the prompt has the rule; failed first: dropped).

### Sent message shows at once (owner report, 2026-12-04)

The user's message appeared only together with the reply. `AiAssistantBloc`
now adds it to the list as soon as it is sent (the stored history replaces it
when the reply arrives; a failed send keeps it and shows the error), and the
list scrolls to the typing bubble under it. Tests:
`ai_assistant_send_order_test.dart` (both failed first) and the typing-bubble
test in `ai_conversation_screen_test.dart`.
