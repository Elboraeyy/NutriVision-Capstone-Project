# Skill: Asset Management

## Use this skill when

A design or feature needs an icon, illustration, image, or font that is not yet
in the project, or when existing assets are renamed, replaced, or removed.

## Rules

- Prefer an existing Material icon (`Icons.*_rounded`) when it expresses the
  design adequately. Export a custom asset only when no suitable icon exists.
- Prefer SVG (rendered with the existing `flutter_svg` package) for icons and
  illustrations; use PNG only for photographic or raster content. Provide PNGs
  at a resolution that stays sharp at the largest `AppResponsive` scale (1.14).
- Store production assets under `assets/images/<feature>/` with `snake_case`
  file names that describe the content, for example
  `assets/images/meals/empty_plate.svg`. Shared brand assets stay in
  `assets/images/`.
- Register every path in the `flutter: assets:` section of `pubspec.yaml` and add
  a constant to `AppAssets` in `lib/core/constants/app_assets.dart`. Never use
  raw asset path strings in widgets.
- Changing `pubspec.yaml` (even only the asset list) requires explicit owner
  approval. It is not a dependency change, but it is a project configuration
  change.
- Never reference remote Figma image URLs from code; download the asset first.
  Raw design exports live in `docs/figma/<feature>/<frame>/assets/` and are
  copied into `assets/images/` only during an approved implementation.
- Do not add duplicate assets: search `assets/` and `AppAssets` first.
- Keep files small: remove unused SVG metadata and avoid embedded raster images
  inside SVGs. Confirm the license or ownership of every third-party asset.
- Give meaningful images a semantic label; mark decorative images as excluded
  from semantics.

## Workflow

1. List the assets the design needs and check which already exist.
2. Choose icon, SVG, or PNG for each new asset.
3. Copy the approved export from `docs/figma/` into `assets/images/<feature>/`.
4. After approval, register it in `pubspec.yaml` and `AppAssets`.
5. Use it through `AppAssets` with a semantic label or explicit exclusion.
6. Verify with `flutter analyze`, `flutter test`, and a render of the screen.

## Common mistakes

- Using `Image.network` with a Figma export URL.
- Hard-coding `'assets/images/...'` strings in widgets.
- Adding an asset to the folder but not to `pubspec.yaml` (or the reverse).
- Exporting an icon that already exists in Material Icons.
