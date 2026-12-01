# NutriVision

### AI-Driven Dietary Health Assistant

NutriVision is a cross-platform Flutter application that helps users make better dietary decisions through AI-powered nutritional guidance, meal analysis, healthy alternatives, and personalized recipe suggestions.

## Main Features

- AI-generated nutritional advice and personalized recipes.
- Healthy alternatives based on user preferences and dietary restrictions.
- Meal history and nutritional insights.
- Meal-log synchronization through a backend repository (planned integration).
- Responsive and user-friendly interface.

## Technologies

- Flutter & Dart
- `flutter_bloc` for state management
- `go_router` for navigation
- Git & GitHub
- Unit and widget testing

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

Most repositories still use in-memory implementations so the UI and domain
flows can be developed independently of a backend. The recipe recommendations
(Discover, Recipe Search, Recipe Details, Saved Recipes, and the Home AI
suggestion) read the Supabase meal catalog; other features will move to
backends later behind their existing repository contracts.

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

The repository also contains a ready scaffold for the next product slices:
`nutrition`, `meals`, `ai_assistant`, and `recommendations`. Their folders are
intentionally empty until the team defines the domain contracts. Shared
transport concerns belong in `lib/core/network/`, while protected API and AI
provider calls belong outside the Flutter client under `backend/`.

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

The project is actively being built. Run `dart format .`, `flutter analyze`,
and `flutter test` before submitting changes.
