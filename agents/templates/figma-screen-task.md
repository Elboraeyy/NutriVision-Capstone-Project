# Agent Task Template: Implement a Figma Screen

Copy this prompt when asking an AI agent to implement a Figma frame:

```text
Read AGENTS.md, ARCHITECTURE.md, agents/skills/figma-design-implementation.md,
agents/skills/ui-implementation.md, and agents/skills/flutter-feature.md before
editing. Implement the following Figma design:

Figma link: <figma.com/design/...?node-id=...>
Feature: <existing or new feature under lib/features/>
Route: <existing or new named route>
States to support: <default, loading, empty, error, ...>
Out of scope: <anything that must not change>

Requirements:
- Check docs/figma/<feature>/ before fetching the design; store new references there.
- Write design notes with a token mapping and wait for approval before coding.
- Treat Figma-generated code as reference only.
- Reuse AppColors, AppResponsive, AppTheme, AppSystemUi, and lib/core/widgets/.
- Follow the feature-first Clean Architecture and register dependencies in
  lib/app/app.dart and routes in lib/app/router/app_router.dart.
- Do not add dependencies, a backend, or new tokens without approval.
- Compare the result with the cached reference using
  agents/skills/visual-testing.md (renders stay under build/visual_review/).
- Run dart format ., flutter analyze, and flutter test.

Report changed files, design differences, verification results, and limitations.
```
