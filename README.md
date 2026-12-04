# NutriVision

### AI-Driven Dietary Health Assistant

NutriVision is a cross-platform Flutter application that helps users make better dietary decisions through AI-powered nutritional guidance, meal analysis, healthy alternatives, and personalized recipe suggestions.

## Main Features

- Sign in with email or Google; onboarding for goals, body metrics, diet,
  allergies, and favorite foods, with daily targets worked out from them.
- Home dashboard with today's calories, macros, water, and an AI meal
  suggestion.
- Meal logging: scan a meal photo (Gemini estimates the foods), add foods
  manually, a food diary with swipe to delete, and meal details.
- Meal plans: generate multi-day plans that mix catalog recipes with
  AI-written ones, swap meals, and log planned meals.
- AI assistant chat that knows your goals and allergies and writes recipes.
- Discover: the Supabase recipe catalog, search, and saved recipes.
- Progress and nutrition insights for the day, the week, and the month.
- Profile: edit photo and name, goals and preferences, notifications,
  privacy, data export, and account deletion.

## Technologies

- Flutter & Dart
- `flutter_bloc` for state management
- `go_router` for navigation
- Firebase Authentication and Cloud Firestore (accounts and per-user data)
- Supabase (recipe catalog) and a Supabase Edge Function calling Gemini (AI)
- Git & GitHub
- Unit and widget testing (more than 1,000 tests)

## Project documentation

The project deliverables are available in [`docs/pdfs`](docs/pdfs), with an
index and short description in [`docs/README.md`](docs/README.md):

- [`Project Planning & Management`](docs/pdfs/nutrivision_project_planning.pdf)
  — project overview, plan, roles, risk mitigation, and KPIs.
- [`Literature Review`](docs/pdfs/nutrivision_literature_review.pdf)
  — feedback and evaluation, suggested improvements, and final grading
  criteria.
- [`Requirements Gathering`](docs/pdfs/nutrivision_requirements_gathering.pdf)
  — stakeholder analysis, user stories and use cases, and functional and
  non-functional requirements.

Accounts and per-user data (profile, preferences, meal logs, meal plans,
water, saved recipes) are in Firebase; the recipe catalog is read from
Supabase; AI answers come from Gemini through the `ai-chat` Edge Function.
The AI chat history and the profile photo stay on the device. In-memory
repositories are the test defaults. Details:
[`docs/user-data-architecture.md`](docs/user-data-architecture.md) and
[`docs/ai-assistant-architecture.md`](docs/ai-assistant-architecture.md).

## Running with Supabase

The app reads the public Supabase project URL and **anon** key at compile time.
It stops at startup with a `SupabaseConfigException` when they are missing.

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<public-anon-key>
```

Or put the two `KEY=value` lines in a local `.env` file (ignored by Git) and
run `flutter run --dart-define-from-file=.env`. Use the same flags for
`flutter build`.

Never use the `service_role` key in the app. Tests do not need credentials:
they use the in-memory repositories and fake data sources.

## Firebase Authentication

Sign-in uses Firebase Authentication (email/password and Google), and each
user's profile is stored in Cloud Firestore at `users/{uid}`. Recipes stay in
Supabase. One-time setup for project `nutrivision-apk`:

1. **Android Google sign-in (debug):** print the debug key fingerprints:

   ```bash
   keytool -list -v -alias androiddebugkey -storepass android -keypass android \
     -keystore ~/.android/debug.keystore
   ```

   (Windows: `%USERPROFILE%\.android\debug.keystore`; or run
   `cd android && ./gradlew signingReport`.) In the Firebase console open
   Project settings → Your apps → the Android app
   `com.example.nutrivision_capstone_project` → Add fingerprint, add the
   **SHA-1** and **SHA-256**, then download `google-services.json` again into
   `android/app/`.
2. **Android release:** when you create the upload keystore, add its SHA-1
   and SHA-256 the same way. If the app uses Play App Signing, also add the
   **app signing key** fingerprints from Play Console → Test and release →
   App integrity. Download `google-services.json` again after each change.
   (The release build is still signed with the debug key; see
   `android/app/build.gradle.kts`.)
3. **iOS (on macOS):** the app targets iOS 15.0 (required by Firebase).
   Run `flutter pub get`, then `flutter build ios --no-codesign` (or
   `flutter run` on a simulator). Flutter resolves the plugins with Swift
   Package Manager; if it falls back to CocoaPods, run
   `cd ios && pod install --repo-update`. Google Sign-In returns to the app
   through the URL scheme in `ios/Runner/Info.plist`.
4. **Web:** keep `localhost` and your hosting domain under Authentication →
   Settings → Authorized domains. Google uses a popup; if the browser blocks
   it, the app asks the user to allow pop-ups.
5. **Firestore rules:** deploy [`firestore.rules`](firestore.rules) with
   `firebase deploy --only firestore:rules` (or paste them in the console).
   Until then profile writes are rejected (they are retried later).

Tests do not need Firebase: they use the memory-only
`InMemoryAuthRepository` and hand-written fakes.

## AI (Gemini through Supabase)

The Gemini key never reaches the app. The Edge Function
[`backend/supabase/functions/ai-chat`](backend/supabase/functions/ai-chat)
verifies the user's Firebase ID token and calls Gemini for the chat, the
meal photo scan, typed-food checks, and meal plan recipes. Deploy it again
after any change to its code:

```bash
supabase secrets set GEMINI_API_KEY=<key from Google AI Studio> --project-ref <ref>
supabase secrets set GEMINI_MODEL=<model id> --project-ref <ref>
supabase secrets set FIREBASE_PROJECT_ID=nutrivision-apk --project-ref <ref>
supabase functions deploy ai-chat --project-ref <ref> --workdir backend
```

Its logic tests are in `logic_test.ts` (`deno test` in that folder). When the
AI is unavailable the app falls back to its local replies and to catalog-only
meal plans.

## Architecture

The project follows Clean Architecture by feature:

```text
lib/features/<feature>/
  data/          concrete repository implementations
  domain/        entities, repository contracts, use cases
  presentation/ blocs, cubits, screens, and widgets
```

Shared repositories are registered in `lib/app/app.dart` with
`MultiRepositoryProvider`, then injected into feature use cases and blocs.
Feature workflows use `Bloc<Event, State>`; Cubit is reserved for small local
UI state such as password visibility and terms selection. Home dashboard
sections live in `lib/features/home/presentation/widgets/` so route screens
stay focused on composition.

Features: `auth`, `onboarding`, `home`, `meals`, `nutrition`, `meal_plan`,
`water_tracker`, `progress`, `ai_assistant`, `recommendations`, `profile`,
`splash`, and `welcome`. Shared transport concerns belong in
`lib/core/network/`, while protected API and AI provider calls belong outside
the Flutter client under `backend/`.

For the complete coding-agent rules and project conventions, read
[`AGENTS.md`](AGENTS.md).

For the detailed feature architecture and AI-agent handoff guide, read
[`ARCHITECTURE.md`](ARCHITECTURE.md).

For the architecture scaffold acceptance criteria, read
[`agents/tests/stages/08-architecture-scaffold.md`](agents/tests/stages/08-architecture-scaffold.md).

Project-specific agent skills, templates, and the inventory of tool-specific
instructions are collected in [`agents/README.md`](agents/README.md).

## iOS IPA builds

The GitHub Actions workflow in [`.github/workflows/ios-ipa.yml`](.github/workflows/ios-ipa.yml)
builds and uploads an unsigned IPA artifact on pushes to `main` or manual
workflow runs. See [`docs/ios-ipa.md`](docs/ios-ipa.md) for download and Apple
signing details.

## Team

- Mohamed Samy
- Hager Awadeen
- Menna Khalill
- Hoda Mohamed
- Nancy Ahmed

## Instructor

- Rana Mohy

## Project

This is the graduation project of the fifth round of the Digital Egypt Pioneers Initiative (DEPI), Cross-Platform / Flutter track.

Run `dart format .`, `flutter analyze`, and `flutter test` before submitting
changes.
