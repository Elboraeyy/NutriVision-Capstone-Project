# Figma Reference Cache

This directory stores Figma design references so the team and AI agents can
implement, review, and compare screens without requesting the same design from
Figma again. Figma API access is rate-limited; reuse these files first.

The rules for using these references are in
[`agents/skills/figma-design-implementation.md`](../../agents/skills/figma-design-implementation.md).

## Layout

```text
docs/figma/
  <feature>/                 # matches lib/features/<feature>/
    <frame-slug>/            # kebab-case frame name, e.g. meal-details
      reference.png          # Figma screenshot of the frame
      design-notes.md        # source, layout, token mapping, states, questions
      variables.json         # Figma variable definitions used by the frame
      assets/                # raw exports; copied to assets/images/ only when approved
```

## design-notes.md header

Every `design-notes.md` starts with:

```text
Figma file key: <key>
Node ID: <id, e.g. 12:345>
Frame: <name> (<width>×<height>)
Fetched: <YYYY-MM-DD>
Status: analyzed | approved | implemented | outdated
```

## Rules

- One folder per frame; update it only when the design changes, and set
  `Status: outdated` on references that no longer match Figma.
- Store only design material. Do not store credentials, access tokens, personal
  data, or Figma export URLs.
- Files here are documentation. Production assets live in `assets/images/` and
  are registered through `AppAssets` (see
  [`agents/skills/asset-management.md`](../../agents/skills/asset-management.md)).
- Local visual renders are not stored here; they belong in the ignored
  `build/visual_review/` directory.
