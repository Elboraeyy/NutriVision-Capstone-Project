# AI, Allergy Safety, and Honest Labels Test Plan

## Scope

Owner request (2026-12-02): review everything that involves AI or meal
suggestions and fix what is wrong or misleading. This plan covers phase 1,
safety and honesty. Later phases (a better chat with several recipe cards,
better Home suggestions, a catalog-based meal plan) have their own plans.

## Findings and fixes

1. **Allergy filtering did nothing for the real catalog.** Supabase recipes
   carry no allergen data, so `Recipe.isSafeFor` was always true, and the
   assistant told a user with a milk allergy that "Caprese Chicken" was
   "verified free of Milk". Fix: `lib/core/utils/allergens.dart` gives one
   vocabulary (Milk = Dairy, Gluten = Wheat, ...) and detects allergens from
   the title and ingredient names; `MealRecipeMapper` stores them in
   `Recipe.allergens`; recipes, meal plan templates, the scan draft, Add Food,
   and the meal review all compare through it. Detection is conservative
   and only as complete as the listed ingredients; nothing is called
   "verified" any more.
2. **Misleading texts.** The "verified free of X" reply, the chat note, the
   Discover line "Uses your saved food preferences & allergy settings", the
   Home line "Closes N g of your protein gap" (it could not), "tailored to
   your preferences", "AI suggestion" on rule-based Home and Diary cards,
   "AI meal suggestions" in Insights, and the Privacy text "How photos are
   used" (no photo is analyzed) now say what is true.
3. **Meal scan was a fake.** It never read the photo and always returned the
   same sample foods, labeled AI. It was first hidden, then rebuilt for real
   at the owner's request (2026-12-02): the photo is analyzed by Gemini; see
   [`meal_photo_scan.md`](meal_photo_scan.md).
4. **AI consent was on by default.** `ProfileSettings.allowAiContext` is now
   false by default (also when missing from stored data). Until the user turns
   it on, the chat explains what changes and what is sent, with a "Turn on
   personalized answers" button. Existing stored values are kept.
   **Reversed by the owner on 2026-12-04:** it is on again for new accounts
   (no stored settings), so AI answers and AI meal plans work from the start;
   settings saved before without the field stay off, and the user can turn
   it off in Privacy & Data. Tests: `ai_context_consent_test.dart`,
   `privacy_data_screen_test.dart`.

## Verification Cases

1. "Dairy" and "Milk", "Gluten" and "Wheat" are the same allergen; unknown
   labels compare as they are.
2. Mozzarella, yogurt, butter, cream, and parmesan are Milk; coconut milk,
   cocoa butter, and butternut squash are not; almond milk is Tree nuts and
   soy milk is Soy; eggplant, nutmeg, and buckwheat are not flagged.
3. Eggs, gluten, soy (soy sauce is Soy and Gluten), fish, shellfish, sesame
   (tahini, hummus), and nuts are detected; gluten-free flours and noodles are
   not gluten.
4. A catalog recipe with mozzarella is not safe for a Milk or Dairy user; one
   without allergen ingredients stays safe; the title counts.
5. (Superseded by the real scan, see `meal_photo_scan.md`.)
6. The consent setting is off by default; the chat banner shows while it is
   off, turning it on saves it and hides the banner, and it is hidden once on.
7. The remaining texts (Home description, Diary label, Discover, Insights,
   Privacy) match what the app does.

Executable tests: `test/features/allergens_test.dart` (14 cases; against the
previous mapper and `Recipe.isSafeFor`, the two catalog cases fail),
`test/features/ai_context_consent_test.dart`
(against the old default, the default case fails), and the updated
`home_screen_test`, `food_diary_test`, `recipe_presentation_test`,
`insights_screen_test`, `discover_screen_test`, `privacy_data_screen_test`,
`welcome_screen_test`, and `ai_conversation_screen_test`.

## Manual check

1. With a milk allergy saved, Discover and Home never show Caprese Chicken or
   any recipe with cheese, yogurt, butter, or cream; recipes show "Contains:
   Milk" where they have it.
2. Open the AI chat with the setting off: the banner appears and answers are
   general; tap "Turn on personalized answers": it disappears and answers use
   your targets.
3. Scanning is covered in `meal_photo_scan.md`.

## Known limits

- Allergen detection works on English ingredient names. A recipe whose
  ingredients are incomplete can still hide an allergen, which is why the
  texts say to read the label.
- The catalog's recipe categories are lowercase (`lunch`, `dinner`,
  `breakfast`, `snack`) and the mapper already handles that; it has only 50
  meals (17 lunch, 17 dinner, 11 breakfast, 5 snack), which is thin once
  allergies and diets are applied (planned: grow it with reviewed data).
