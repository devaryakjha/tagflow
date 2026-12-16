# Contributor guide

This is the single guide for people and coding agents working in this
repository. `CLAUDE.md` points here; keep project guidance in this file only.

## What Tagflow is

Tagflow is a typed rich content document for Dart and Flutter. Content is an
immutable `TagflowDocument`: a list of blocks from a sealed hierarchy, each
with a stable string id. Text is a flat list of `Span`s with marks and an
optional link. Markdown and HTML are adapters into that model, and its JSON
form is the one wire format.

The `rebuild` branch carries the ground-up `1.0` rebuild (tracked on the
Canvas project board). `main` still holds the `1.0.0-beta` line until the
rebuild replaces it, and `stable` keeps the `0.0.x` HTML renderer for fixes.

## Workspace

A Dart pub workspace driven by Melos (root `pubspec.yaml`):

| Path | What it is |
| --- | --- |
| `packages/tagflow` | Pure Dart: model, JSON codec, content policy, Markdown and HTML adapters |
| `packages/tagflow_flutter` | Renderer: `TagflowView`, `TagflowRegistry`, `TagflowTheme`, semantics |
| `packages/tagflow_kata` | kata bridge: `DocumentReader` cursor and `TagflowReaderView` |

The Flutter version is pinned in `.fvmrc`, and CI reads the same file. The
SDK floor is Flutter 3.50.0 and the Dart 3.14 it ships with, for every
package, including the pure Dart core.

## Commands

Run everything from the repository root.

```bash
dart pub get
dart run melos bootstrap
dart run melos run validate        # analyze + format check + tests (what CI runs)
dart run melos run goldens:update  # regenerate baselines (Linux, Flutter from .fvmrc)
```

`dart run melos run validate` must pass before a PR is ready.

## Architecture

```text
 Markdown ──► MarkdownAdapter / MarkdownStream ─┐
 HTML ──────► HtmlAdapter (package:tagflow/html)├─► TagflowDocument ─► TagflowView
 JSON ──────► TagflowJson + ContentPolicy.apply │        (tagflow_flutter, via TagflowRegistry)
 app code ──────────────────────────────────────┘
```

- **Model** (`tagflow/lib/src/model/`). `Block` is sealed, so every
  renderer, codec and policy is an exhaustive `switch`; a new block type is a
  compile error everywhere it is not handled. `ContainerBlock`s can replace
  their children (`withChildren`). Content that is not built in is an
  `EmbedBlock` with a namespaced type id (`acme.chart@1`). Ids are unique in a
  document; the constructor throws on duplicates.
- **JSON** (`tagflow/lib/src/json/`). Strict decode with kiso's
  `DecodeException` and a JSON Pointer path. Plain spans may be bare
  strings. The envelope is `{format: tagflow.document, version: 1, revision,
  body}`.
- **Content policy** (`tagflow/lib/src/policy/`). Every adapter applies one,
  and decoded JSON goes through `ContentPolicy.apply` before it renders.
  Defaults: `http`, `https`, `mailto` only, no `data:` images, drop rather
  than placeholder, bounded depth and size.
- **Renderer** (`tagflow_flutter`). Registry precedence: app overrides, then
  extensions, then built-ins, then the fallback. Builders render children
  through `TagflowBlockContext.render` so precedence holds at every depth.
  Every block is keyed by its id. Semantics are part of each built-in.
- **Patches** (`tagflow/lib/src/patch/`). A `DocumentPatch` is kiso's
  `Patch<TreeOp<Block>>`: `replace`, `insert`, `remove` and `move` by block
  id, based on a revision. `document.apply(patch)` returns a kiso `Result`
  (`changed`, `stale`, `unknown`, `invalid`) and applies all or nothing.
  `MarkdownStream` publishes one patch per update.
- **Shared types.** Envelopes, revisions, result codes, decode errors and
  tree patches come from `kiso`; do not add local copies.
- **Dependencies on sibling repos.** During development, kiso (and later
  kata) come in by git from their `main` branch, so a merged change arrives
  with `dart pub upgrade`, and the packages are `publish_to: none`. Publish
  only at milestones: switch those to hosted versions in one pass, then
  release. To edit two repos at once locally, point a
  `pubspec_overrides.yaml` at your checkouts (do not commit it).

## Conventions

- Lints come from `analysis_options.yaml` (very_good_analysis rules, strict
  casts, inference and raw types). `flutter analyze --fatal-infos` must be
  clean.
- 80-column lines, `dart format`, package imports only.
- Document every public API with a `///` comment, and export it from the
  package barrel. Keep the main import small; advanced APIs get their own
  library (as `package:tagflow/html.dart` does).
- Use `// ignore:` only with a reason next to it.
- Follow the HTML specification for HTML behavior and note any deviation in a
  code comment.
- Apply text scale to `fontSize` directly rather than through
  `Text.rich(textScaler: ...)`, so nested content does not compound it.

## Tests

- Keep tests lean and behavior-focused: one file per feature, table-driven
  where cases repeat, and no test that only restates the implementation.
  CI time is a cost.
- Name tests by behavior, for example
  `'should keep unchanged block state after an update'`.
- Cover empty input, deep nesting, policy rejections and id collisions where
  they apply.
- Goldens (tag `golden`) live in `tagflow_flutter/test/goldens/`, load the
  bundled fonts, and are rendered on Linux with the pinned Flutter.

## Releases

- Each package keeps its own `CHANGELOG.md`; those are the release notes.
- Bump versions in the package `pubspec.yaml` and changelog, then push a tag:
  `tagflow-v<version>` or `tagflow_flutter-v<version>`. The publish workflows
  check the tag against the pubspec and publish through pub.dev OIDC.
- At a milestone, switch git dependencies to hosted versions, remove
  `publish_to: none`, and run `dart run melos run publish:dry-run` before
  tagging.
- The plan to 1.0 is on the Canvas project board
  (https://github.com/orgs/karyalabs/projects/1).
