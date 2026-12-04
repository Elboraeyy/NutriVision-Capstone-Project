---
name: nv-figma-to-flutter
description: NutriVision Figma-to-Flutter workflow and Figma design analysis. Analyzes a Figma frame into cached design notes with a NutriVision token mapping, waits for owner approval, then drives implementation, visual comparison, and review through the project's Clean Architecture.
when_to_use: Use when the user shares a figma.com link, or asks to implement, build, port, or analyze a screen, component, or flow from Figma for NutriVision. Pass "analyze-only" to stop after the design notes.
argument-hint: <figma-url> [analyze-only]
---

# NutriVision Figma-to-Flutter workflow

This skill adds Claude-specific tool steps only. The rules live in the shared
guides; read them, do not restate them:

- [AGENTS.md](../../../AGENTS.md) and [ARCHITECTURE.md](../../../ARCHITECTURE.md)
- [figma-design-implementation.md](../../../agents/skills/figma-design-implementation.md)
- [discovery-planning.md](../../../agents/skills/discovery-planning.md)
- [flutter-feature.md](../../../agents/skills/flutter-feature.md)
- Cache layout: [docs/figma/README.md](../../../docs/figma/README.md)

## Phase 1 — Analyze (always)

1. Parse the URL: `figma.com/design/<fileKey>/<name>?node-id=<a-b>` → node ID
   `a:b`; a `/branch/<branchKey>/` URL uses the branch key as the file key.
2. Look in `docs/figma/<feature>/<frame-slug>/`. If `design-notes.md` exists and
   is not `outdated`, use it and make **no** Figma call.
3. Otherwise, fetch once, using only the `mcp__figma__*` tools (never the
   claude.ai Figma connector) — each call needs the user's approval and counts
   against a small monthly quota:
   - `create_session` with the file key;
   - `get_metadata` only if the node is unclear;
   - load the `figma:figma-design-to-code` skill, then `get_design_context`;
   - `get_screenshot` → save as `reference.png`;
   - `get_variable_defs` → save as `variables.json`;
   - `download_assets` only for assets the notes list as required.
4. Map every value to NutriVision tokens using `mcp__plugin_dart-flutter_dart-mcp-server__lsp`
   / Grep over `lib/core/theme/` and `lib/core/widgets/` to find existing matches.
5. Write `design-notes.md` with the sections required by the shared guide.
6. Present the notes and an implementation plan. **Stop and wait for explicit
   approval.** With `analyze-only`, end here.

## Phase 2 — Build (after approval)

Invoke the `nv-flutter-ui-build` skill with the approved notes.

## Phase 3 — Verify

1. Invoke `nv-visual-compare` for the implemented frame(s).
2. Invoke `nv-review` with scope `all`.
3. Hand off using [documentation-handoff.md](../../../agents/skills/documentation-handoff.md).

## Never

- Use Figma write tools (`use_figma`, `generate_figma_design`, `create_new_file`,
  `upload_assets`, Code Connect writes); they are denied in project settings.
- Paste Figma-generated code into `lib/`.
- Use plugin skills listed as excluded in [CLAUDE.md](../../../CLAUDE.md).
- Add dependencies, a backend, or new tokens without owner approval.
