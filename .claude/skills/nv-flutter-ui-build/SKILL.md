---
name: nv-flutter-ui-build
description: NutriVision Flutter UI implementation, responsive sizing, and asset placement. Builds approved screens and widgets through the feature-first Clean Architecture using AppColors, AppResponsive, shared core widgets, Bloc/Cubit rules, named routes, and the asset-management guide.
when_to_use: Use after the owner approves design notes or an implementation plan for a NutriVision screen, widget, or flow; when fixing layout overflow or responsive issues; or when a design needs new icons, images, or illustrations.
---

# NutriVision UI build

Claude-specific steps only. Rules come from:

- [AGENTS.md](../../../AGENTS.md) and [ARCHITECTURE.md](../../../ARCHITECTURE.md)
- [flutter-feature.md](../../../agents/skills/flutter-feature.md)
- [ui-implementation.md](../../../agents/skills/ui-implementation.md)
- [design-system.md](../../../agents/skills/design-system.md)
- [state-management.md](../../../agents/skills/state-management.md)
- [performance-accessibility.md](../../../agents/skills/performance-accessibility.md) (responsive sizing from Figma)
- [asset-management.md](../../../agents/skills/asset-management.md)
- [figma-design-implementation.md](../../../agents/skills/figma-design-implementation.md)

## Before editing

1. Confirm an approved plan or design notes exist (`docs/figma/<feature>/...`).
2. Open the most similar existing screen and its widgets file; reuse
   `AppOverlayScaffold`, `AppGreenHeader`, `AppFloatingNavigationBar`,
   `AppActionButton`, `AppTextField`, and `AppToast`.
3. Read `lib/app/app.dart` and `lib/app/router/app_router.dart` for wiring.

## Implementation order

1. Domain: entity → repository contract → use case(s).
2. Data: in-memory repository (no backend).
3. Presentation: Bloc with separate `<feature>_event.dart` / `<feature>_state.dart`
   files for workflows, Cubit only for local state; thin route screen; sections
   in `presentation/widgets/`.
4. Wiring: `MultiRepositoryProvider` / `MultiBlocProvider` in `lib/app/app.dart`,
   named route in `lib/app/router/app_router.dart`.
5. Responsive: convert Figma values to the 390-wide reference and wrap them in
   `AppResponsive.value` / `AppResponsive.font`; no fixed device widths.
6. Assets: follow the asset guide; ask before any `pubspec.yaml` asset edit.
7. Tests: Bloc tests that dispatch events, widget tests for the screen
   (`dart-flutter:flutter-add-widget-test`), plus the test plan under
   `agents/tests/features/`.

## Tools

- Dart MCP: `analyze_files` and `lsp` while editing; with a running app,
  `dtd` → `hot_reload` → `get_runtime_errors` → `widget_inspector`.
- Plugin skills allowed here: `dart-flutter:flutter-add-widget-test`,
  `dart-flutter:flutter-fix-layout-issues`,
  `dart-flutter:flutter-build-responsive-layout` (layout techniques only — not
  its architecture advice), `dart-flutter:dart-fix-runtime-errors`.

## Quality checks

- No hard-coded colors outside `AppColors`, no raw `fontSize` without
  `AppResponsive.font`, no raw asset path strings.
- Screens do not call repositories; no new dependencies; no new tokens without
  approval; `AppToast` only where `AGENTS.md` allows.
- Works at 320×568, 390×844, 430×932 and text scale 1.3 without overflow.
- `dart format .` (asks for approval), `flutter analyze`, `flutter test` pass.
