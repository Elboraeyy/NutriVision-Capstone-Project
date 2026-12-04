# Meal Photo Scan Test Plan

## Scope

Owner request (2026-12-02): "Scan a meal" must be real. The photo is analyzed
by Gemini, which returns the meal's name, its foods, and their estimated
calories and macros; the user reviews and saves. Specification:
[`docs/ai-assistant-architecture.md`](../../../docs/ai-assistant-architecture.md),
section 2b. Owner approvals: the `image_picker` package (`pubspec.yaml`,
`pubspec.lock`, camera and photo library texts in `ios/Runner/Info.plist`)
and a one-time consent kept on the device.

- Backend: `backend/supabase/functions/ai-chat/` gains `mode: "scan"`
  (`parseScanRequest`, `buildScanBody`, `parseScanReply` in `logic.ts`).
- Meals domain: `MealPhoto`, `ScannedMeal`/`ScannedFood`,
  `MealScanException`, contracts `MealScanRepository` and `MealPhotoPicker`,
  use cases `PickMealPhoto`, `AnalyzeMealPhoto`, `GetMealPhotoConsent`,
  `SetMealPhotoConsent`.
- Meals data: `ImagePickerMealPhotoPicker`, `SupabaseMealScanRemoteDataSource`,
  `AiMealScanRepository`, `ScannedMealMapper`, `NoMealPhotoPicker` (tests).
- Presentation: `MealScanBloc`; the camera and analyzing screens;
  `MealScanResultReady` in `MealsBloc` builds the review draft (it replaces
  the old event that always produced the same sample foods);
  `MealDraft.photoBytes` and `scanNote`.
- `lib/main.dart` creates the real sources; `NutriVisionApp` receives
  `mealScanRemoteDataSource` and `mealPhotoPicker`.
- Home shows "Scan a meal" again, and the welcome label says "Scan meals".

## Verification Cases

1. The first scan asks "Send this photo to an AI service?" before anything is
   picked or sent; "Not now" sends nothing and stores nothing (it asks again
   next time); "Allow and continue" stores the answer on the device and
   later scans do not ask.
2. An allowed scan picks the photo, shows the Analyzing screen with it,
   analyzes it, and opens Make it your meal by itself with the
   meal name, each food with its amount in grams, and the note "Estimated
   from your photo (confidence: ...)". A different photo gives a different
   draft.
3. Each food's nutrition per 100 g comes from the estimate for its weight;
   low confidence marks portions "check"; a food with a known allergen carries
   it (the review screen alerts for the user's allergies). The photo is not
   saved with the meal.
4. Calories that disagree with the macros are recomputed; items with
   missing or impossible values are dropped; at most 12 foods are kept;
   links and control characters are removed; an unusable answer is
   "unavailable".
5. Failures return to the scanner with a clear message: not a meal,
   service unavailable (offline, signed out, timeout), free limit used up,
   unreadable or oversized photo, camera or photos not allowed. Cancelling
   the camera does nothing.
6. When the estimate is ready, the review opens by itself in place of the
   Analyzing screen; Back from the review returns to the scanner.
7. A second request while one runs is ignored; a result that arrives before
   the Analyzing screen is built still reaches review.
8. On the proxy: bad photo types, bad base64, and oversized photos are
   rejected; a reply is checked; links are stripped; a photo without food is
   `not_food`; a food reply with no usable item is `no_items` (422), which
   the app shows as an unreadable photo, not as an unavailable service; a
   reply cut off at the output limit keeps its complete values.

Executable tests: `test/features/meal_scan_test.dart` (mapper, repository,
`MealScanBloc`, and the review draft), `test/features/home_scan_flow_test.dart`
(Home to scanner to consent to analyzing to review to details, plus Not now,
no second question, not food, unavailable, denied camera, and the empty
Recently logged card), `test/features/meal_review_test.dart`,
`test/features/meal_details_test.dart`, `test/features/full_figma_flow_test.dart`
(review and save with a scanned estimate), and
`backend/supabase/functions/ai-chat/logic_test.ts` (case 7, Deno; the same
checks were also run with Node against `logic.ts`, but the Deno file itself
has not been run).

## Manual check (owner, after deploying the function and a model that accepts images)

1. Home → Scan a meal → Take photo: the notice appears once; Allow; the camera
   opens (iOS and Android ask for permission the first time); after the
   photo, "A closer look" shows it, then the review opens by itself with the meal
   name and foods with grams.
2. Edit an amount or remove a food; the totals change; Confirm & save puts
   the meal in the diary (without the photo).
3. Choose photo (gallery) with a photo of something that is not food: "That
   doesn't look like a meal."
4. Airplane mode: the "AI service isn't available" message with the option to
   log food manually.
5. With a milk allergy saved, scan a photo with cheese: the review screen
   alerts.

## Known limits

- Portions and calories from a photo are rough; hidden ingredients (oil,
  sauces) are not seen. The text says so and the user reviews every meal.
- Each scan uses one request of the free Gemini quota; a larger image model
  or paid plan would be needed for heavy use.
- The free Gemini tier may let Google use photos to improve its products
  (stated in the consent notice).
- Web is not a target of the scan (no `dart:io` use, but the camera plugin
  behavior on web was not checked).

## Live camera in the scanner (2026-12-02)

The scanner frame shows the live camera (`camera` package, approved dependency
change) instead of opening the system camera app: back camera, medium-high
resolution JPEG (about 1280 px, far below the 3 MB limit), flash and 1×/2×
zoom working on the camera. "Take photo" captures from the preview and sends
it through the same consent and analysis flow (`MealScanPhotoProvided`); the
photo is never saved. If the camera cannot start within 8 s (permission
denied, no camera) the frame says so and "Take photo" falls back to the system
camera; "Choose photo" is unchanged. The camera is released when the app goes
to the background and started again on return. Android declares the CAMERA
permission (camera optional); iOS keeps `NSCameraUsageDescription`.

Tests: `live_camera_viewfinder_test.dart` (handle, no-camera fallback),
`meal_scan_test.dart` (live-camera photo and consent). The live preview, the
permission prompt, flash, zoom, and the background/resume behavior need a
device check by the owner: open Home > Scan a meal, allow the camera, see the
preview inside the frame, toggle flash and zoom, take a photo and confirm the
review screen.

### No Continue button (owner request, 2026-12-04)

The Analyzing screen has only "Cancel analysis"; the review opens by itself
when the estimate is ready. Test: `meals_and_recipes_test.dart` "AnalyzingMealScreen
renders without errors" expects no "Continue to review" (failed first).
