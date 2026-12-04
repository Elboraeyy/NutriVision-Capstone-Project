---
name: nv-review
description: NutriVision review covering architecture guarding, UI/UX design review, and Flutter code review. Checks layer boundaries, Bloc/Cubit choice, composition root and routing, visual language, accessibility, AppToast use, tests, and security against the project's quality gates, and reports prioritized findings.
when_to_use: Use before handoff or commit of any NutriVision change, after changes under lib/, or when the user asks for an architecture audit, UX review, or code review. Pass a scope of arch, ux, code, or all (default all).
argument-hint: [arch|ux|code|all]
---

# NutriVision review

Rules — read the ones for the chosen scope:

- **arch:** [architecture-audit-refactor.md](../../../agents/skills/architecture-audit-refactor.md)
  (including the history of its repaired violations), [state-management.md](../../../agents/skills/state-management.md),
  Gate 2 of [quality-gates.md](../../../agents/tests/quality-gates.md).
- **ux:** [ui-implementation.md](../../../agents/skills/ui-implementation.md),
  [performance-accessibility.md](../../../agents/skills/performance-accessibility.md),
  [stage 03 UI checklist](../../../agents/tests/stages/03-ui-test.md), Gate 3.
- **code:** [templates/review-task.md](../../../agents/templates/review-task.md),
  [testing-verification.md](../../../agents/skills/testing-verification.md),
  [security-privacy.md](../../../agents/skills/security-privacy.md), Gates 4–5.

## Steps

1. Determine the change set with `git status --short` and `git diff` (read-only).
2. **arch:** Grep imports for `presentation → data` and `domain → package:flutter`;
   Grep screens and widgets for `context.read<...Repository>` and repository
   calls; confirm new repositories and Blocs are registered in `lib/app/app.dart`
   and routes in `lib/app/router/app_router.dart`; confirm `pubspec.yaml` and
   `pubspec.lock` are unchanged unless approved. Use Dart MCP `lsp` for
   references.
3. **ux:** check visual-language preservation, states, contrast, labels, tap
   targets (≥ 48 logical px), color-independent meaning, and that every
   `AppToast` is justified. Use `widget_inspector` when an app is running.
4. **code:** check correctness, immutability, error paths, test coverage, dead
   code, secrets, and generated files. Run `flutter analyze`, `flutter test`, and
   `git diff --check`. Optionally suggest the built-in `/code-review` for a
   deeper bug hunt.
5. Report findings in the format from the audit guide (Finding · Priority P0–P3 ·
   Location · Risk · Repair · Test). The three formerly deferred violations
   were repaired on 2026-12-01; report any other existing violation as a
   finding and do not fix it without owner approval.

## Never

- Fix findings without the user's approval; this skill reports.
- Relax lints, tests, or permission rules to make a review pass.
