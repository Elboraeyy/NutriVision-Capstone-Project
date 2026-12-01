# Claude project instructions

The canonical project instructions are imported below. Follow them completely.
This file adds Claude Code–specific operations only; it must never introduce a
conflicting set of architecture or styling rules.

@AGENTS.md
@ARCHITECTURE.md

## Precedence

`AGENTS.md` > `ARCHITECTURE.md` > `agents/skills/*` > `.claude/skills/*` >
plugin skills. When a plugin skill disagrees with the project guides, the
project guides win.

## Current owner decisions

These stay in force until the project owner revokes them:

- Preserve the feature-first Clean Architecture exactly; no refactors of
  existing features.
- The three known architecture violations in
  `agents/skills/architecture-audit-refactor.md` were repaired with the
  owner's approval on 2026-12-01; none is deferred. Do not fix other
  existing violations without approval; report them.
- Backends are limited to the approved ones: Firebase Authentication and
  Cloud Firestore for accounts and per-user data, and Supabase for the
  read-only recipe catalog, as specified in
  `docs/user-data-architecture.md`, plus the stateless Gemini proxy (Supabase
  Edge Function `ai-chat`) approved on 2026-12-01 and specified in
  `docs/ai-assistant-architecture.md`. Do not connect any other API, backend,
  or service, and never change Firebase/Supabase configuration, set secrets,
  deploy functions, or deploy `firestore.rules` (the owner does).
- Do not change dependencies in `pubspec.yaml` / `pubspec.lock`.
- Present a plan and wait for explicit approval before creating or modifying
  files, and before Git operations that change branches, commits, or history.
- New branches use the `CONTRIBUTING.md` prefixes (`feature/`, `fix/`, `docs/`,
  `test/`, `chore/`).

## Claude tooling

- **Figma:** use the `mcp__figma__*` tools only (not the claude.ai Figma
  connector, and register no additional Figma server). Load the
  `figma:figma-design-to-code` skill before `get_design_context`. The Figma seat
  has a very small monthly call quota: check `docs/figma/` first and fetch each
  frame at most once. Figma write tools are denied in `.claude/settings.json`.
- **Dart/Flutter MCP** (`mcp__plugin_dart-flutter_dart-mcp-server__*`): use
  `analyze_files` and `lsp` while editing; `dtd`, `hot_reload`,
  `get_runtime_errors`, and `widget_inspector` with a running app. `pub`,
  `pub_dev_search`, `roots`, and `flutter_driver_command` require approval and
  are not needed under the current decisions.
- **Editing:** use the Edit and Write tools. The `apply_patch` instruction in
  `AGENTS.md` refers to other agent terminals.
- **Permissions:** `.claude/settings.json` asks before every file edit, format,
  dependency, and mutating Git command. Never weaken it to finish a task.

## Excluded plugin skills

Do not use these plugin skills; they conflict with the architecture or add
dependencies:

- `dart-flutter:flutter-apply-architecture-best-practices` (MVVM/ChangeNotifier,
  type-grouped folders, optional use cases)
- `dart-flutter:flutter-setup-declarative-routing` (routing already exists)
- `dart-flutter:flutter-use-http-package`,
  `dart-flutter:flutter-implement-json-serialization` (backend work)
- `dart-flutter:dart-generate-test-mocks`,
  `dart-flutter:dart-migrate-to-checks-package`,
  `dart-flutter:flutter-add-integration-test`,
  `dart-flutter:flutter-setup-localization` (new dependencies)
- `dart-flutter:flutter-add-widget-preview` (adds annotations to source)

## Project skills

| Skill | Use it when | Builds on |
| --- | --- | --- |
| `nv-figma-to-flutter` | A Figma link or "implement/analyze this design" | `agents/skills/figma-design-implementation.md`, `discovery-planning.md`, `flutter-feature.md` |
| `nv-flutter-ui-build` | Building an approved screen, fixing responsive layout, adding assets | `ui-implementation.md`, `design-system.md`, `state-management.md`, `performance-accessibility.md`, `asset-management.md` |
| `nv-visual-compare` | Checking an implementation against the cached Figma reference | `visual-testing.md`, `agents/tests/stages/03-ui-test.md` |
| `nv-review` | Before handoff or commit; architecture, UX, or code review | `architecture-audit-refactor.md`, `agents/tests/quality-gates.md`, `agents/templates/review-task.md` |

## Definition of done

1. `dart format .`
2. `flutter analyze`
3. `flutter test`
4. `git diff --check`
5. The relevant gates in `agents/tests/quality-gates.md` are reviewed.

Use contextual `AppToast` feedback only for meaningful success, failure,
validation blockers, or unavailable actions. Communicate with the owner in the
language they use; keep code, identifiers, file names, and comments in English.
