## Unreleased

- Built-in lists now honor app and extension builders for `listItem`.
  Custom builders control the whole row. Built-in items still renumber
  when a patch inserts a sibling.

- Fix the core table renderer dropping trailing cells when a span from an
  earlier row pushes them beyond the widest explicit row. HTML tables and
  native document patches now grow the grid to fit those cells.

- Rendering reuses the build of a node when the same node instance comes
  back through the same registry with unchanged theme and view options, so
  while a document streams only the changed blocks build again. Errors from
  component builders now replace only the failing node with the error
  widget. ([#119](https://github.com/devaryakjha/tagflow/issues/119))
- `applyPatch` rebuilds only the path to the target and checks only the ids
  a patch adds, using an id index that moves from document to document. A
  `replaceNode` patch on a 13,000-node document drops from about 3 ms to
  about 40 µs. New `benchmark:streaming` melos script.
  ([#120](https://github.com/devaryakjha/tagflow/issues/120))
- Add `TagflowContentPolicy.baseUrl`. With a base, relative and
  scheme-relative URLs are resolved and then checked against the allowed
  schemes. Without one, scheme-relative URLs and relative images are
  rejected with the new `TagflowUrlDecisionReason.missingBaseUrl`, and
  relative links are kept as written. Previously `//host/path` passed as a
  relative URL without a scheme check.
  ([#121](https://github.com/devaryakjha/tagflow/issues/121))
- The default error widget shows a neutral message in release builds
  instead of the exception text.
- Accessibility ([#122](https://github.com/devaryakjha/tagflow/issues/122)):
  headings are exposed as headers with their level; links, node tap targets
  and the disclosure toggle take keyboard focus, show a focus ring and
  activate with Enter or Space (links inside flowing text get one focus
  stop each and a highlight); the disclosure indicator is a drawn chevron
  excluded from semantics, and the toggle reports its expanded state;
  images with an empty `alt` are treated as decorative; table header cells
  carry a "Column header" hint in both the core table and `tagflow_table`.
- Add a package `example/` and fix README snippets that did not compile;
  CI now compiles every README snippet.
  ([#124](https://github.com/devaryakjha/tagflow/issues/124))

## 1.0.0-beta.2

The frozen API release. The public surface is recorded in
`docs/specs/2026-06-12-beta-public-api-freeze-review.md` and guarded by an
API snapshot test; later betas only fix bugs and remove the options this
release deprecates.

### Upgrading from 1.0.0-beta.1

Run `dart fix --apply` first: it removes `loadingBuilder:` and
`enableImageCache:`. Then check these:

- **Exhaustive switches.** `TagflowNodeKind` gained `disclosure`,
  `disclosureSummary`, `tableCaption`, `callout` and `custom`. It does not
  gain values again before 2.0.
- **Content policy.** `allowedTags: {}` now allows nothing. Remove it, or
  pass `null`, to allow every tag that is not blocked.
- **Hand-built documents.** Renderers no longer read the `htmlTag` hint. Use
  the typed kinds, `checked`, `expanded`, `presentation.display` and
  `inlineSemantics`. `copyWith(kind: ...)` is gone.
- **Native JSON.** Callouts become `TagflowNodeKind.callout` with a typed
  `tone`, and the codec rejects mistyped `checked`, `expanded`, `display`,
  `tone`, `semantics` and custom `type` attributes.
- **Markdown tasks.** Read `node.checked` instead of the `taskChecked`
  metadata key.
- **Goldens.** Heading sizes follow the text theme, colours follow the
  ambient theme in dark mode, and table cells flow inline content as one
  paragraph.
- **Upgrade both packages together**: `tagflow_table` `1.0.0-beta.2` needs
  `tagflow` `1.0.0-beta.2`.


### Added

- `TagflowRenderTheme`, typed styling for the built-in components: text
  styles per node kind (paragraph, each heading level, link, strong,
  emphasis, inline code, code block, blockquote, table header), spacing,
  and the border, code, quote, table header and highlight colours. Unset
  fields follow the ambient `Theme`. Pass it as `renderTheme:` on
  `Tagflow.html`, `Tagflow.markdown`, `Tagflow.document` and
  `TagflowMarkdownStreamView`, or for a subtree with
  `TagflowRenderThemeScope`. No sizes or colours are hard-coded in the
  built-ins any more. ([#112](https://github.com/devaryakjha/tagflow/issues/112))
- `theme: TagflowTheme(...)` now affects the runtime renderer: its named
  styles are mapped onto the render theme with
  `TagflowRenderTheme.fromTagflowTheme`.
- The HTML adapter keeps a safe subset of inline CSS (`color`,
  `background-color`, `text-align`, `font-weight`, `font-style`,
  `text-decoration`, `font-size`) as a typed `TagflowInlineStyle` on
  `TagflowPresentation.inlineStyle`, and the built-ins apply it.
  `TagflowContentPolicy.allowInlineStyles` turns it off.

- `maxDepth` (default 128) and `maxNodes` (default 50000) on
  `TagflowContentPolicy`, applied by the HTML, Markdown and native block
  adapters and the Markdown stream. Content over a limit is cut off and
  follows `unsupportedBehavior` instead of throwing. New
  `TagflowContentLimit` enum names the limit in placeholder metadata.
  `colspan` and `rowspan` are clamped to 1000 and 65534 as the HTML
  specification does. Adapting 10000 nested elements dropped from about
  11 s to about 2 s (the HTML tokenizer's own cost), and a cell with
  `colspan="100000"` from about 11 s to a few milliseconds.
  ([#111](https://github.com/devaryakjha/tagflow/issues/111))

- `documentId:` on `Tagflow.html` and `Tagflow.markdown` to name the adapted
  document. ([#108](https://github.com/devaryakjha/tagflow/issues/108))
- Value equality on `TagflowHtmlAdapter`, `TagflowHtmlNodeIdStrategy` and
  `TagflowNativeBlockAdapter`.
  ([#109](https://github.com/devaryakjha/tagflow/issues/109))

- Data-driven fixes (`lib/fix_data.yaml`) so `dart fix --apply` and IDE quick
  fixes migrate deprecated call sites: `Tagflow(html: ...)` to
  `Tagflow.html(...)`, `TagflowOptions(...)` to `TagflowViewOptions(...)`
  when no `renderBoundary` is passed, `options:` to `viewOptions:` on
  `Tagflow`, `Tagflow.html`, `Tagflow.document` and
  `TagflowHtmlAdapter.parse`, `TagflowScope(options: ...)` to
  `TagflowScope.view(viewOptions: ...)`, and `ErrorWidgetBuilder` to
  `TagflowErrorWidgetBuilder`.
- Typed node fields for things the renderer used to read from the
  `htmlTag` metadata key ([#113](https://github.com/devaryakjha/tagflow/issues/113)):
  - `TagflowNodeKind.disclosure` and `disclosureSummary`, with
    `TagflowDocumentNode.disclosure(expanded: ...)` and
    `TagflowDocumentNode.disclosureSummary(...)`. HTML `<details open>` maps
    to `expanded: true`.
  - `TagflowNodeKind.tableCaption` and `TagflowDocumentNode.tableCaption`.
  - `TagflowDocumentNode.checked` on list items, set by the Markdown adapter
    for GFM task items.
  - `TagflowDisplay` and `TagflowPresentation.display`, so a container can
    flow inline without inline semantics. The HTML adapter sets it for
    inline elements such as `span`.
  - `TagflowInlineSemantic.code`, used for `kbd` and `samp`. The HTML adapter
    also maps `cite`, `dfn` and `var` to emphasis, `ins` to underline and
    `s` to deleted.
  - Native blocks: `disclosure`, `disclosureSummary` and `tableCaption`
    kinds, `checked` on `listItem`, `expanded` on `disclosure` and
    `display` on `container`.
- Native JSON gaps ([#114](https://github.com/devaryakjha/tagflow/issues/114)):
  - Text and container blocks take a `semantics` attribute, a list of
    `TagflowInlineSemantic` names, so bold, italic, strikethrough and similar
    runs can be sent inside a paragraph. `TagflowNativeBlock.text` and
    `.container` take `semantics:`.
  - An `append-root` patch operation and
    `TagflowNativeBlockPatch.appendRootChildren`, for streaming new
    top-level blocks.
  - `TagflowNodeKind.callout` with `TagflowCalloutTone` and `title`, and a
    built-in callout component. Its accent colours are
    `calloutNeutralColor`, `calloutInfoColor`, `calloutSuccessColor`,
    `calloutWarningColor` and `calloutDangerColor` on `TagflowRenderTheme`.
  - The codec rejects mistyped `checked`, `expanded`, `display`, `tone` and
    `semantics` attributes with the JSON path of the attribute.
- `TagflowSelectableOptions.imageSelectionBehavior` now works on the runtime
  path: with `selectable.enabled`, copying a selection that covers an image
  gives its alt text, its alt text and URL, or the text from the new
  `imageSelectionTextBuilder`, which takes the image `TagflowDocumentNode`
  ([#115](https://github.com/devaryakjha/tagflow/issues/115)).

- `TagflowNodeKind.custom`, `TagflowDocumentNode.custom(type: ...)` and
  `TagflowDocumentNode.customType` for content with no built-in kind, rendered
  with `TagflowComponentRegistry(customComponents: {...})` (also on
  `TagflowComponentRegistry.components`). Native JSON gains a `custom` block
  with a required `type` attribute. `TagflowNodeKind` now only gains values in
  a major release. ([#117](https://github.com/devaryakjha/tagflow/issues/117))
- Every public API is documented, and `public_member_api_docs` is on.
- `TagflowComponentContext.renderBlockContent(node)` renders a node's
  children the way the built-in table cell does, flowing inline runs as one
  rich text. `tagflow_table` uses it for cells.
  ([#118](https://github.com/devaryakjha/tagflow/issues/118))
- A public API snapshot test fails on any unintended change to the exported
  surface, and a migration guide covers moving from `0.0.8` to `1.0`.
  ([#86](https://github.com/devaryakjha/tagflow/issues/86))

### Deprecated

- `TagflowViewOptions.enableImageCache` and `loadingBuilder` on the
  `Tagflow` constructors. Neither had any effect; both are removed before
  1.0.0, and `dart fix --apply` removes them from your code.
- `TagflowSelectableOptions.imageSelectionBehaviorTextBuilder`, which takes
  the legacy `TagflowImgElement`. Use `imageSelectionTextBuilder`.

### Changed

- `TagflowHtmlAdapter` reads the `package:html` DOM directly instead of going
  through the legacy `TagflowParser` and element tree, so the runtime no
  longer depends on the legacy pipeline
  ([#116](https://github.com/devaryakjha/tagflow/issues/116)). Output is the
  same, except that table cell ids no longer count the padding slots the
  legacy parser inserted under a `rowspan`. Adapting is 5 to 25% faster on
  the benchmark fixtures, and 8x faster on the hostile span table.
  `TagflowHtmlDocumentBridge` moved with the rest of the legacy code and is
  still exported from `package:tagflow/legacy.dart`.
- **Breaking:** the registry no longer reads `htmlTag` from node metadata or
  presentation hints. It stays as provenance metadata. A document built by
  hand that relied on an `htmlTag` hint for disclosures, captions, inline
  flow or bold, italic and similar styles must use the typed kinds, fields
  and `inlineSemantics` instead. `TagflowNodeKind` has three new values, so
  exhaustive `switch`es over it need new cases.
- **Breaking:** native `callout` blocks adapt to `TagflowNodeKind.callout`
  instead of a `container` with a `calloutTone` hint, and a callout `tone`
  must be `neutral`, `info`, `success`, `warning` or `danger`.
  `TagflowNativeBlock.callout(tone:)` takes a `TagflowCalloutTone`, and
  `TagflowNativeBlockPatch.targetNodeId` is nullable (it is `null` for
  `append-root`).
- **Breaking:** GFM task state moved from the `taskChecked` metadata key to
  `TagflowDocumentNode.checked`. `isMarkdownTaskItem` and
  `markdownTaskChecked` still work.

- Default heading sizes now come from the ambient text theme (`h1` to `h6`
  use `headlineLarge`, `headlineMedium`, `headlineSmall`, `titleLarge`,
  `titleMedium` and `titleSmall`, bold), and `small`, `sub` and `sup` are
  0.85 of the surrounding size instead of a fixed 12. Goldens changed
  accordingly.

- **Breaking:** `TagflowContentPolicy.allowedTags` is nullable and defaults
  to `null`, which allows every tag that is not blocked. An empty set now
  allows no tags instead of all of them. Remove `allowedTags: {}` to keep the
  old behavior. ([#117](https://github.com/devaryakjha/tagflow/issues/117))
- **Breaking:** `TagflowDocumentNode.copyWith` no longer takes `kind`. Build
  a new node with the kind's constructor.
- `TagflowComponentRegistry.components` no longer requires `components`.

### Fixed

- Tables with `rowspan` or `colspan` no longer show "Unsupported content"
  cells in the core renderer. The parser's padding cells are no longer part
  of the adapted document, and the core table lays rows out on a plain grid
  with empty cells (it also no longer throws on ragged rows). Spans still
  need `tagflow_table`.
  ([#106](https://github.com/devaryakjha/tagflow/issues/106))
- `span` and the other HTML phrasing elements without their own semantics
  (`abbr`, `cite`, `kbd`, `q`, `s`, `time` and so on) adapt to inline
  containers, `wbr` adapts to a zero-width space, and under the default
  `TagflowUnsupportedBehavior.drop` childless unsupported nodes are removed
  during adaptation, so the placeholder only shows with `preservePlaceholder`.
  ([#107](https://github.com/devaryakjha/tagflow/issues/107))
- Changing the `html:` or `markdown:` string no longer remounts the whole
  tree: the document ID no longer depends on the content, so unchanged nodes
  keep their state. ([#108](https://github.com/devaryakjha/tagflow/issues/108))
- `Tagflow` no longer re-parses on every parent rebuild when `viewOptions`
  has inline callbacks or the adapter is not `const`. Only the source, the
  adapter, the document ID or `viewOptions.debug` trigger a re-parse.
  ([#109](https://github.com/devaryakjha/tagflow/issues/109))
- The built-in link, image and inline components work when
  `TagflowComponentRegistry.render` is called outside a `Tagflow` widget,
  falling back to default view options.
  ([#110](https://github.com/devaryakjha/tagflow/issues/110))

## 1.0.0-beta.1 - 2026-10-22

The AI answers release: Markdown input, streaming Markdown, and a code block
hook, on the same `TagflowDocument` runtime as HTML and native JSON.

### Upgrading from 1.0.0-beta.0

A caret constraint on a prerelease accepts later prereleases, so apps on
`tagflow: ^1.0.0-beta.0` move to this release on `flutter pub upgrade`.
Production apps should pin exact versions (`tagflow: 1.0.0-beta.1`) and
upgrade on purpose. There are no removed APIs, but check these before
shipping:

- **Widget tests.** Inline runs inside a paragraph, heading, link or list item
  now render as one `Text.rich`, so `find.text('bold')` no longer finds a
  single bold run. Match the whole block text with
  `find.text('Some bold text', findRichText: true)`, or use
  `find.textContaining(..., findRichText: true)`.
- **Rendered text.** HTML source whitespace now collapses the way CSS
  `white-space: normal` does. Text that rendered as `Strongbold` now renders as
  `Strong bold`, and source newlines inside a paragraph become spaces instead
  of line breaks. Use `<br>` for an intended break.
- **Visuals and goldens.** Inline content wraps word by word, `<pre>` keeps
  its indentation, and built-in surfaces and borders are tinted from the
  ambient text color (links are lighter on dark backgrounds). App golden tests
  that cover Tagflow content will need new baselines.
- **Analyzer.** The legacy converter API is now `@Deprecated`. Behavior is
  unchanged, but CI that runs `flutter analyze --fatal-infos` (or treats
  `deprecated_member_use` as an error) will fail until call sites move to the
  replacements listed under Deprecated, or the lint is relaxed.
- **Dependencies.** `tagflow` now depends on `markdown: ^7.3.1`. Apps that pin
  an older `markdown` must raise it.
- **tagflow_table.** `tagflow_table` `1.0.0-beta.1` requires this release;
  upgrade the two packages together.

### Added

- `TagflowMarkdownAdapter` and `Tagflow.markdown(markdown: ...)` for GitHub
  Flavored Markdown (headings, emphasis, strikethrough, inline and fenced
  code, lists, task lists, blockquotes, links, autolinks, images, tables,
  footnotes and horizontal rules), built on `package:markdown`. Markdown
  adapts into a normal `TagflowDocument`, so content policy, the component
  registry and `tagflow_table` apply unchanged.
- Deterministic block-index node IDs for Markdown documents, so re-adapting a
  longer prefix of the same Markdown keeps earlier IDs stable.
- `TagflowMarkdownRawHtmlBehavior` to adapt raw HTML in Markdown through the
  HTML adapter and content policy (default), drop it, or keep it as literal
  text.
- `TagflowMarkdownNodeMetadata` inspectors (`markdownTag`,
  `isMarkdownTaskItem`, `markdownTaskChecked`, `isMarkdownRawHtml`).
- `TagflowMarkdownStream` and `TagflowMarkdownStreamView` for Markdown that
  arrives in chunks, such as streamed AI answers. Only the open tail block is
  re-parsed, closed blocks keep their ids and node instances, partial fences,
  list markers and table headers are held back until they are complete, and
  every change is published as `TagflowDocumentPatch`es. Closing the stream
  yields the same document as a one-shot parse.
- `TagflowDocumentPatch.appendRootChildren` to append top-level nodes.
- `TagflowCodeBlockOptions` on `TagflowViewOptions.codeBlock` with a
  `TagflowCodeHighlighter` extension point for code block syntax
  highlighting, an optional copy-to-clipboard button, and an `onCopy`
  callback. Core keeps no highlighting dependency.
- Checkbox markers for task list items in the built-in list component.
- Golden tests for every built-in node kind in light and dark themes, pinning
  `Tagflow.html(...)` output for representative HTML and proving deprecated
  entry points render pixel-identical output to their replacements.

### Changed

- Inline children of paragraphs, headings, links, list items and other text
  blocks render as one `Text.rich` with nested spans, so bold, italic, links
  and inline code wrap word by word instead of breaking onto their own lines
  (#95). App overrides, extension components, node tap targets and images are
  still rendered through the registry, embedded as `WidgetSpan`s.
- HTML source whitespace collapses the way CSS `white-space: normal` does: the
  space between adjacent inline elements is kept, source newlines become
  spaces, and `<br>` is the only line break (#98).
- Built-in surfaces and borders (code blocks, inline code, blockquotes,
  tables, horizontal rules, the unsupported chip) are tinted from the ambient
  text color, so they stay visible in dark themes, and links use a lighter
  color on dark backgrounds (#100).
- `TagflowMetadata` compares nested maps and lists by value, so equal nodes
  adapted from raw HTML attributes compare equal.
- HTML `<pre><code class="language-x">` code blocks carry the language from
  the nested `<code>` element when `<pre>` has no class.

### Fixed

- Spaces and tabs inside `<pre>` are preserved, so code blocks keep their
  indentation (#99).

### Deprecated

The legacy converter API is deprecated for removal in tagflow 2.0. Nothing is
removed or changed in behavior during 1.x; deprecated APIs only produce
analyzer warnings that name their runtime replacement:

- `package:tagflow/legacy.dart` (library-level deprecation), including
  `ElementConverter`, `TagflowConverter`, `TagflowParser`, and
  `TagflowHtmlDocumentBridge`. Use `TagflowComponentRegistry` with
  `Tagflow.html(...)` / `Tagflow.document(...)`, and `TagflowHtmlAdapter`.
- The `converters:` parameter and field on `Tagflow`. Use `registry:`.
- The default `Tagflow(html: ...)` constructor. Use `Tagflow.html(...)`.
- `TagflowOptions`, the `options:` parameters on `Tagflow` and
  `TagflowHtmlAdapter.parse(...)`, `Tagflow.options`, `TagflowScope.options`,
  and the `TagflowScope(options: ...)` constructor. Use `TagflowViewOptions`
  (`viewOptions:`) and `renderBoundary:`.
- The `ErrorWidgetBuilder` typedef. Use `TagflowErrorWidgetBuilder`.

## 1.0.0-beta.0 - 2026-06-16

- Promotes the native rich content runtime line to the first beta prerelease.
- Adds the package-owned reference app route for app-authored structured
  content, controlled HTML compatibility, semantic tables, media overrides,
  unsupported-content fallback, and runtime document patch updates.
- Adds public adapter metadata inspectors and view-owned node tap callbacks.
- Adds report-only benchmark, profile, memory evidence, and native runtime gate
  tooling for release qualification without making public performance claims.
- Keeps HTML support available through the first-party adapter and
  `Tagflow.html(...)` while `TagflowDocument` remains the canonical runtime
  input.

## 1.0.0-alpha.3 - 2026-06-12

- Adds first-class semantic runtime support for HTML `<details>` and
  `<summary>` through the built-in component registry. Disclosure nodes render
  as native expandable Flutter widgets, preserve the HTML `open` attribute,
  keep mixed inline summary content inline, and bridge back to legacy
  `details` / `summary` tags.
- Removes the unused `TagflowNativeBlockAdapter.strictUnsupportedKinds`
  constructor option. Unknown native JSON block kinds fail during
  `TagflowNativeBlockCodec` decode in the alpha transport; placeholder fallback
  applies only to known blocks rejected by adapter policy.
- Documents the strict native transport `schemaVersion: 1` policy for document
  and patch envelope decode.
- Documents alpha compatibility support windows for `TagflowOptions`,
  `package:tagflow/legacy.dart`, and the first-party `tagflow_table`
  extension posture.
- Records report-only cold/warm native JSON profile smoke evidence and labels
  benchmark profile phases without making public performance claims.

## 1.0.0-alpha.2 - 2026-06-11

- Adds `TagflowNativeBlockCodec` for decoding and encoding trusted, data-only
  native JSON document payloads without routing app-controlled content through
  HTML.
- Adds `TagflowNativeBlockPatchEnvelope` for ordered native patch payloads,
  covering decode/adapt/apply flows for replace, append-children,
  insert-before, and remove operations.
- Documents the native JSON document path:
  `TagflowNativeBlockCodec.decodeDocument(...)` ->
  `TagflowNativeBlockAdapter.adapt(...)` -> `Tagflow.document(...)`.
- Documents the patch envelope path:
  `TagflowNativeBlockCodec.decodePatchEnvelope(...)` ->
  `TagflowNativeBlockAdapter.adaptPatches(...)` ->
  `TagflowDocument.applyPatches(...)`.
- Enforces native transport `schemaVersion: 1` for decoded native JSON
  documents and patch envelopes, with pathful failures for unsupported schema
  versions and unknown patch operations.
- Adds the example app `Native JSON Transport` screen for trusted
  app-controlled JSON documents and patch envelopes.
- Adds `Tagflow.html(..., registry: ...)` so HTML-origin runtime documents can
  use the same semantic registry override path as `Tagflow.document(...)` while
  preserving the legacy custom converter bridge.
- Adds the report-only native transport benchmark lane,
  `benchmark:native-transport`, for measuring JSON decode, document
  adaptation, patch envelope decode, patch adaptation, and runtime patch
  application overhead.
- Adds a report-only native JSON profile lane,
  `TAGFLOW_RENDERER=tagflow_native_json` with
  `TAGFLOW_FIXTURE=native_ai_answer`, for rendering decoded native block JSON
  through the example profile harness.
- This prerelease does not introduce a CMS sync protocol, JavaScript execution,
  arbitrary webpage rendering, Flutter widget serialization, or public
  performance claims. Benchmark evidence remains local and report-only.

## 1.0.0-alpha.1

- Introduces the native rich content runtime direction for Tagflow.
  `TagflowDocument` is now the canonical render input for new runtime usage.
- Adds `Tagflow.html(...)` as the preferred HTML entry point and
  `TagflowHtmlAdapter` as the first-party adapter from HTML into the runtime
  document model.
- Adds `Tagflow.document(...)` for rendering prebuilt semantic documents.
- Adds `TagflowContentPolicy` so adapter input can be filtered with explicit
  rules for unsafe tags, URL schemes, images, and unsupported content.
- Adds the semantic `TagflowComponentRegistry` extension point for runtime node
  rendering, including built-in renderer override support.
- Adds `TagflowViewOptions` for runtime view concerns while keeping
  `TagflowOptions` as an alpha compatibility wrapper.
- Keeps render-boundary support for HTML input through `Tagflow.html(...)`,
  `TagflowHtmlAdapter`, and the legacy options bridge.
- Curates the main `package:tagflow/tagflow.dart` barrel around alpha runtime
  APIs and moves parser, converter, selector, and legacy node compatibility
  APIs to `package:tagflow/legacy.dart`.
- Adds an alpha benchmark harness for fixtures, parser microbenchmarks, and
  widget render benchmarks. The harness is intended for local baseline tracking
  and does not yet support broad production performance claims.
- This is an alpha prerelease. Browser parity, arbitrary CSS, JavaScript, rich
  editing, streaming parsing, and stable internals are not promised.

## 0.0.8

 - **FEAT**(parser): add `TagflowRenderBoundary` for optional HTML comment based render ranges.
 - **TEST**: add parser coverage for start-only, end-only, paired, missing-marker, and exact comment matching behavior.

## 0.0.7

 - **FIX**(text_converter): ensure `linkTapCallback` fires for anchors that wrap nested widgets and show correct pointer cursor.
 - **TEST**: add widget test verifying link tap callback behavior.

## 0.0.6

 - **PERF**: Comprehensive performance optimizations (~75-80% faster parsing and rendering)
   - Cached RegEx patterns in StyleParser and NodeParser (5-10x faster)
   - Optimized string operations (substring vs replaceAll, reduced toLowerCase calls)
   - Single-pass declaration parsing (50-60% faster)
   - Optimized edge insets and size parsing (30-50% faster)
   - Static enum lookup maps for O(1) access
   - Pre-parsed CSS selectors with global cache (3-4x faster selector matching)
   - Optimized text children conversion (20-30% faster)
   - DRY helper methods for border and shadow parsing
 - **REFACTOR**: Split parseInlineStyle into organized helper methods for better maintainability
 - **REFACTOR**: Extract magic numbers to named constants in theme.dart
 - **FIX**: Delegated style parsing in extensions to optimized StyleParser methods

## 0.0.5

 - **FIX**(text_converter): prevent text scale factor from compounding in nested elements.

## 0.0.4

 - Graduate package to a stable release. See pre-releases prior to this version for changelog entries.

## 0.0.4-dev.0

 - **FIX**(parser): update node validation logic to allow valid empty nodes. ([677c4d48](https://github.com/devaryakjha/tagflow/commit/677c4d48f854555c1340b44d73c934c49ac781e4))
 - **FEAT**(converter): enhance toString method to include custom and built-in converters. ([2f5f5e65](https://github.com/devaryakjha/tagflow/commit/2f5f5e65c7872b8d63ff556ecc9cf7b47347d547))

## 0.0.3+2

 - Graduate package to a stable release. See pre-releases prior to this version for changelog entries.

## 0.0.3-dev.0+2

 - **FIX**(styled_container): remove unnecessary blank line before container return. ([cf0b4a2d](https://github.com/devaryakjha/tagflow/commit/cf0b4a2d5ce98f6a7dfb193c7bf2b451dd1f82e7))
 - **FIX**(styled_container): refactor _needsContainer method for clarity and improve layout handling. ([93974336](https://github.com/devaryakjha/tagflow/commit/939743362f37203cda5b37845f317c7b4f7fd6d4))

## 0.0.3+1

 - Graduate package to a stable release. See pre-releases prior to this version for changelog entries.

## 0.0.3-dev.0+1

 - **FIX**(tagflow): remove unnecessary whitespace in _parseHtml method. ([0598eb40](https://github.com/devaryakjha/tagflow/commit/0598eb40bcb351988c2e9dc90d82f8ff51b2b59c))
 - **FIX**(tagflow): streamline HTML parsing by reusing parser instance. ([9f823bd8](https://github.com/devaryakjha/tagflow/commit/9f823bd86016613d76b3026bc9c525bde2857c5a))

## 0.0.3

 - **REFACTOR**(parser): simplify constructor and improve debug handling. ([fa5c05e1](https://github.com/devaryakjha/tagflow/commit/fa5c05e175ffae3cc067f207f92f61d15ed53677))
 - **FIX**: update SDK constraints to require Dart 3.7.0 or higher. ([c3640f90](https://github.com/devaryakjha/tagflow/commit/c3640f909e6139a04b9afda2d50777a9986b31fa))
 - **FIX**(selectable_adapter): add content length and selection range methods. ([00204089](https://github.com/devaryakjha/tagflow/commit/00204089eba01941704938913664ac8e58afb736))
 - **FEAT**(style): add maxTextLines property to TagflowStyle for text element configuration. ([804d8956](https://github.com/devaryakjha/tagflow/commit/804d8956ad2b52bc5f336ca3b392e3eec4e2989e))

## 0.0.2+1

- `TagflowParser` now honors the `debug` flag from `TagflowOptions`

## 0.0.2+1

- Update flutter version to 3.29.2

## 0.0.1+1

- Graduate package to a stable release. See pre-releases prior to this version for changelog entries.

## 0.0.1-dev.0+1

- **FIX**(style): simplify SizeValue instantiation by removing unit specification. ([8b58622b](https://github.com/devaryakjha/tagflow/commit/8b58622b113098eb08eb69fc1af3fef6e8994c20))
- **FIX**(style): update merge logic to respect inherit property in TagflowStyle. ([739be1f7](https://github.com/devaryakjha/tagflow/commit/739be1f75327d2da51390473b1b02031679ac8db))

## 0.0.1

- Graduate package to a stable release. See pre-releases prior to this version for changelog entries.

## 0.0.1-dev.17

- **FEAT**(style): enhance size handling with SizeValue integration. ([41c12f9f](https://github.com/devaryakjha/tagflow/commit/41c12f9f92a1e4a9f36030ea16244d497c7d5b76))
- **FEAT**(style): introduce SizeValue class and enhance size parsing. ([cb7a973e](https://github.com/devaryakjha/tagflow/commit/cb7a973ec3ce0589930e8bf7c97fd7051a0fe488))

## 0.0.1-dev.16

- **FEAT**(tagflow_parser): improve node validation to exclude specific tags. ([eb0a566c](https://github.com/devaryakjha/tagflow/commit/eb0a566c86fc66c409af88db10d454eb9e0e3e8f))
- **FEAT**(tagflow_parser): enhance node validation in parseNodes method. ([007d978c](https://github.com/devaryakjha/tagflow/commit/007d978c0e16801e7f73a6e363195541e981d30f))
- **FEAT**(tagflow_node): add hasChildren property to TagflowNode. ([b8fbd4ea](https://github.com/devaryakjha/tagflow/commit/b8fbd4eabafc96d3acce23144cfb073f97c8d55a))
- **FEAT**(text_converter): add support for bold and italic text elements. ([78dc2d3a](https://github.com/devaryakjha/tagflow/commit/78dc2d3a5ef9bdcc6660c0c78bd1cbbf13f42ab3))
- **FEAT**(tagflow): add softWrap property to TagflowStyle for text elements. ([f628170e](https://github.com/devaryakjha/tagflow/commit/f628170ec7a44f1097a016983c9181091d42c12c))

## 0.0.1-dev.15

- **FIX**(list_converter): update padding in StyledContainer and ListView. ([3a0f27ef](https://github.com/devaryakjha/tagflow/commit/3a0f27efe9e251201786fd0a79849079f93f6444))
- **FEAT**(converter): enhance selector matching with pseudo-selectors and improve theme styling. ([9cc6e29d](https://github.com/devaryakjha/tagflow/commit/9cc6e29d9d55687d5d62b750bd540d76509222bb))
- **FEAT**(tagflow): add inherit property to TagflowStyle and update theme handling. ([5bfe2b66](https://github.com/devaryakjha/tagflow/commit/5bfe2b667018901db977b18f052f4c54ad894f26))
- **FEAT**(text_converter): enhance gesture handling for text nodes. ([a5cea0dd](https://github.com/devaryakjha/tagflow/commit/a5cea0dd039924b8ed79bc80a9bce2302fdade9c))

## 0.0.1-dev.14

- **REFACTOR**(element_test): remove percentage value test for element dimensions. ([0ecbc479](https://github.com/devaryakjha/tagflow/commit/0ecbc4794b7974fdc304d0816ea14b7ebf47fee7))
- **REFACTOR**(node_extension_test): improve test readability and update children setter. ([6441b2a1](https://github.com/devaryakjha/tagflow/commit/6441b2a15701f1902567fff457ef3e5189269607))
- **REFACTOR**(table_element): update attribute assignment in TagflowTableElement constructor. ([85d02452](https://github.com/devaryakjha/tagflow/commit/85d024529ab3532027de312e232e62b973a5b969))
- **REFACTOR**(table_parser): optimize table row handling and improve tag checks. ([9bf99dea](https://github.com/devaryakjha/tagflow/commit/9bf99deab807edc8207a6120a33d4c1566b39cde))
- **REFACTOR**(style,theme): replace default TagflowStyle with TagflowStyle.empty. ([a00adaf0](https://github.com/devaryakjha/tagflow/commit/a00adaf0f61fe4f40857504ee0b93057368ad187))
- **REFACTOR**(styles): enhance border and decoration handling in StyledContainer and TableConverter. ([c4d582c8](https://github.com/devaryakjha/tagflow/commit/c4d582c8194e3c562c3adbe3abfe62edfc9c1db6))
- **FIX**(style_parser_test): update percentage value parsing to return null for invalid inputs. ([7e086796](https://github.com/devaryakjha/tagflow/commit/7e086796a0534f30a05fc99daa819f5623e33915))
- **FIX**(tests): update style_extension tests to use TagflowStyle.empty. ([e2781ef5](https://github.com/devaryakjha/tagflow/commit/e2781ef50252d02cd950ee77baf8f0cca1bc6960))
- **FIX**(tagflow_widget): replace Text with SelectableText in error widget. ([0c622c4a](https://github.com/devaryakjha/tagflow/commit/0c622c4a32056790de051e2677fde44ce1866043))
- **FEAT**(docs): add contributing guidelines and enhance README structure. ([579ec3d6](https://github.com/devaryakjha/tagflow/commit/579ec3d695b2af1811dff3ef52d53f9b677001e5))
- **FEAT**(style_parser): add border parsing functionality to StyleParser. ([7e669181](https://github.com/devaryakjha/tagflow/commit/7e669181f46f4f9121c9462305880935bec93c89))
- **FEAT**(table_element): enhance attribute handling and reparenting logic. ([afb723e7](https://github.com/devaryakjha/tagflow/commit/afb723e7bbb80d4a75cb836bec7637fc103b5d06))
- **FEAT**(theme): enhance TagflowTheme style resolution and add default named colors. ([c461e22d](https://github.com/devaryakjha/tagflow/commit/c461e22d68c5a3358f5e10f66c262c4b4d0a4ac1))
- **FEAT**(tests): add unit tests for TagflowTableElement and CellSpan functionality. ([9b18abb6](https://github.com/devaryakjha/tagflow/commit/9b18abb653f4dacdfab87a38077afb2e2f8c2951))
- **FEAT**(tests): add comprehensive tests for TagflowNode and StyleExtension. ([a8de345f](https://github.com/devaryakjha/tagflow/commit/a8de345fc930e525ef3e1f1d5f04455ff4f6a50e))
- **FEAT**(style_parser): enhance CSS value parsing and validation. ([021a2e4e](https://github.com/devaryakjha/tagflow/commit/021a2e4e1bbf72c9aabe9d3809ebdf9bfb8ff5c9))
- **FEAT**(theme): add transparent color to TagflowTheme color map. ([c7943c4c](https://github.com/devaryakjha/tagflow/commit/c7943c4c27313a20592bd30a954490f9c863c691))
- **FEAT**(table_example,table_converter,table_parser): add support for table captions and enhance rendering. ([76ee33fb](https://github.com/devaryakjha/tagflow/commit/76ee33fbfd4369a19a3908e57d8747770f064388))
- **FEAT**(style,converter,theme): enhance style resolution with inheritance support. ([f8c8ac9e](https://github.com/devaryakjha/tagflow/commit/f8c8ac9e99dd23ed811b072b73b3d92640d9f035))
- **FEAT**(table_example,tagflow_table): enhance table examples and rendering logic. ([ab226159](https://github.com/devaryakjha/tagflow/commit/ab226159fc4d07d88b0a8359bb3537a7d3891bb3))
- **FEAT**(table_example): enhance table examples with new HTML structures and rendering improvements. ([89b191bf](https://github.com/devaryakjha/tagflow/commit/89b191bfdd0a89bf710be451cc6cc4c4def6b82c))

## 0.0.1-dev.13

- **REFACTOR**(parser): clean up and enhance TableParser functionality. ([5e2f943d](https://github.com/devaryakjha/tagflow/commit/5e2f943d5b6c9db62d3eabc75cd42b093d78420d))
- **REFACTOR**(element_test): improve parent-child relationship management in tests. ([8bfa6e01](https://github.com/devaryakjha/tagflow/commit/8bfa6e0192bad10a0d2bf08d9243285550bd8b39))
- **REFACTOR**(table): improve table styling and border handling in converters and theme. ([f80edb36](https://github.com/devaryakjha/tagflow/commit/f80edb366a2ca88bf300bfe9c883fb4d0b5cd7f9))
- **REFACTOR**(table): update table structure and styling in examples and converters. ([f31c51cf](https://github.com/devaryakjha/tagflow/commit/f31c51cfd701a51aedd2040387794864cd4336b6))
- **REFACTOR**(converter): clean up logging and improve element properties. ([ccd443ae](https://github.com/devaryakjha/tagflow/commit/ccd443ae450c495a6c80785c3658292959b55884))
- **REFACTOR**(tagflow): update element models and parsers for improved structure. ([3fb10303](https://github.com/devaryakjha/tagflow/commit/3fb10303f67033447c45a9b4b537eb987d50f53b))
- **FIX**(converter): add line length ignore and update TODO comment. ([6550ad2b](https://github.com/devaryakjha/tagflow/commit/6550ad2bc704c909cafe7b6046f2ab466325a507))
- **FEAT**(table): add TableConverter tests and export parser. ([1d12545a](https://github.com/devaryakjha/tagflow/commit/1d12545acbd0c4732e76edeb99589141c0ba8d9d))
- **FEAT**(img_parser): add unit tests for ImgParser functionality. ([4026ee45](https://github.com/devaryakjha/tagflow/commit/4026ee45049f05534487804ae70504216cd84143))
- **FEAT**(table): enhance table styling and structure in converters and examples. ([5b88f481](https://github.com/devaryakjha/tagflow/commit/5b88f48157851d1ea6489633d365bf9fe0d62174))
- **FEAT**(parser): enhance node parsing and attribute handling. ([f7213efd](https://github.com/devaryakjha/tagflow/commit/f7213efd9b2d941d24d9c50b5e852221e50da03e))
- **FEAT**(node): add hasAttribute method to TagflowNode. ([7b15a4d1](https://github.com/devaryakjha/tagflow/commit/7b15a4d1a70a60872011c287d5c9accb974bcf2d))
- **FEAT**(img): introduce TagflowImgElement and update converters. ([97d47762](https://github.com/devaryakjha/tagflow/commit/97d4776244dce5aa2ac2c77df0ad9a1d7ac5f5fb))
- **FEAT**(tagflow): refactor element handling and introduce TagflowNode. ([a6a617f1](https://github.com/devaryakjha/tagflow/commit/a6a617f151023b50793647dacd2455bce535db3d))
- **FEAT**(table): implement TableConverter and update roadmap. ([60047676](https://github.com/devaryakjha/tagflow/commit/6004767657de88468b2c6c4c46f0a2498be90bd5))

## 0.0.1-dev.12

- **REFACTOR**(parser): clean up and enhance TableParser functionality. ([5e2f943d](https://github.com/devaryakjha/tagflow/commit/5e2f943d5b6c9db62d3eabc75cd42b093d78420d))
- **REFACTOR**(element_test): improve parent-child relationship management in tests. ([8bfa6e01](https://github.com/devaryakjha/tagflow/commit/8bfa6e0192bad10a0d2bf08d9243285550bd8b39))
- **REFACTOR**(table): improve table styling and border handling in converters and theme. ([f80edb36](https://github.com/devaryakjha/tagflow/commit/f80edb366a2ca88bf300bfe9c883fb4d0b5cd7f9))
- **REFACTOR**(table): update table structure and styling in examples and converters. ([f31c51cf](https://github.com/devaryakjha/tagflow/commit/f31c51cfd701a51aedd2040387794864cd4336b6))
- **REFACTOR**(converter): clean up logging and improve element properties. ([ccd443ae](https://github.com/devaryakjha/tagflow/commit/ccd443ae450c495a6c80785c3658292959b55884))
- **REFACTOR**(tagflow): update element models and parsers for improved structure. ([3fb10303](https://github.com/devaryakjha/tagflow/commit/3fb10303f67033447c45a9b4b537eb987d50f53b))
- **FIX**(converter): add line length ignore and update TODO comment. ([6550ad2b](https://github.com/devaryakjha/tagflow/commit/6550ad2bc704c909cafe7b6046f2ab466325a507))
- **FEAT**(table): add TableConverter tests and export parser. ([1d12545a](https://github.com/devaryakjha/tagflow/commit/1d12545acbd0c4732e76edeb99589141c0ba8d9d))
- **FEAT**(img_parser): add unit tests for ImgParser functionality. ([4026ee45](https://github.com/devaryakjha/tagflow/commit/4026ee45049f05534487804ae70504216cd84143))
- **FEAT**(table): enhance table styling and structure in converters and examples. ([5b88f481](https://github.com/devaryakjha/tagflow/commit/5b88f48157851d1ea6489633d365bf9fe0d62174))
- **FEAT**(parser): enhance node parsing and attribute handling. ([f7213efd](https://github.com/devaryakjha/tagflow/commit/f7213efd9b2d941d24d9c50b5e852221e50da03e))
- **FEAT**(node): add hasAttribute method to TagflowNode. ([7b15a4d1](https://github.com/devaryakjha/tagflow/commit/7b15a4d1a70a60872011c287d5c9accb974bcf2d))
- **FEAT**(img): introduce TagflowImgElement and update converters. ([97d47762](https://github.com/devaryakjha/tagflow/commit/97d4776244dce5aa2ac2c77df0ad9a1d7ac5f5fb))
- **FEAT**(tagflow): refactor element handling and introduce TagflowNode. ([a6a617f1](https://github.com/devaryakjha/tagflow/commit/a6a617f151023b50793647dacd2455bce535db3d))
- **FEAT**(table): implement TableConverter and update roadmap. ([60047676](https://github.com/devaryakjha/tagflow/commit/6004767657de88468b2c6c4c46f0a2498be90bd5))

## 0.0.1-dev.11

- **FIX**(style_parser): improve percentage handling in parseSize method. ([74333732](https://github.com/devaryakjha/tagflow/commit/74333732fd930f68d8138ea3ccc8ac819129f72e))
- **FIX**(style_parser): update percentage handling in parseSize method. ([bdac976c](https://github.com/devaryakjha/tagflow/commit/bdac976cdcc79ae28d6ee2a718981c1bb7cc7cf7))

## 0.0.1-dev.8

- **REFACTOR**(theme): update background color methods for consistency. ([dce0e447](https://github.com/devaryakjha/tagflow/commit/dce0e4473efbabb6f4dbadcec405a5706d5f1451))
- **REFACTOR**: enhance blockquote handling and styling in ArticleExample and converters. ([f0ea898b](https://github.com/devaryakjha/tagflow/commit/f0ea898b027d948be2a3b1182408de9f683d9794))
- **REFACTOR**: improve whitespace handling and node validation in TagflowParser. ([685f611d](https://github.com/devaryakjha/tagflow/commit/685f611da0ba98d112422d367bb1755025fc15d2))
- **REFACTOR**: simplify StyledContainer by consolidating style application into a single Container. ([f348677f](https://github.com/devaryakjha/tagflow/commit/f348677f380b25494cb0604261d5616d00ec0322))
- **REFACTOR**(tests): remove redundant test for empty node creation in element_test.dart. ([42259a51](https://github.com/devaryakjha/tagflow/commit/42259a5171fa463f1d299c0c018987a8b6422da7))
- **REFACTOR**: improved tests. ([5ed3bd53](https://github.com/devaryakjha/tagflow/commit/5ed3bd536748a152ea414e842b561c6570ea7bb8))
- **REFACTOR**: moved style enums to appropriate directories. ([af6c78f4](https://github.com/devaryakjha/tagflow/commit/af6c78f44c126d8c99e33bbe600490b998e0128a))
- **FIX**: relax dart SDK constraints in pubspec.yaml files. ([269ad7f2](https://github.com/devaryakjha/tagflow/commit/269ad7f2be0f7c1ae9846f2a2bb99a17cfb73e93))
- **FIX**: correct parent tag reference in ListItemConverter. ([a85fdc6e](https://github.com/devaryakjha/tagflow/commit/a85fdc6edf7dfea0100efc55c697008e0a5726d0))
- **FIX**: improve whitespace handling in TagflowParser. ([a6e879ea](https://github.com/devaryakjha/tagflow/commit/a6e879ea6b675ac8d0a15d40202ff07231d7b3f4))
- **FIX**: checkout to head branch wasn't working properly. ([431906a0](https://github.com/devaryakjha/tagflow/commit/431906a0eecdcd6d33efd89a75c70a6566b4d9b7))
- **FIX**: changelogs. ([5ba34a8d](https://github.com/devaryakjha/tagflow/commit/5ba34a8d3bc7d02bee0036ee0bac6f37f7f67329))
- **FIX**: remove background color from HrConverter style. ([c9c86acd](https://github.com/devaryakjha/tagflow/commit/c9c86acd6c967b764d13d3bdbc461f0e320a47f9))
- **FIX**: update README.md link to main repository. ([ef380f57](https://github.com/devaryakjha/tagflow/commit/ef380f57dcc5cd40da539bf3fa4aeb970db99f88))
- **FEAT**: enhance TagflowOptions and add comprehensive tests for TagflowSelectableOptions. ([c53515ef](https://github.com/devaryakjha/tagflow/commit/c53515ef72719bb9ff260e5c6f5aa2d1ba46973f))
- **FEAT**: add comprehensive tests for ListConverter, TagflowElement, StyleParser, and TagflowTheme. ([b867e392](https://github.com/devaryakjha/tagflow/commit/b867e392cb85bc30443113b434b8419ab34693e4))
- **FEAT**: refactor CodeConverter to extend TextConverter and support additional tags. ([af6fb055](https://github.com/devaryakjha/tagflow/commit/af6fb055f1cf9df87a090ddf5bf0e78ac218e521))
- **FEAT**: enhance TagflowTheme with maxWidth support for code styles. ([19d2c04f](https://github.com/devaryakjha/tagflow/commit/19d2c04f134309e11562d708db4163d650ce40c9))
- **FEAT**: enhance TextConverter to support forced widget spans for specific tags. ([d1497247](https://github.com/devaryakjha/tagflow/commit/d149724717985e1782d123784d1e65a9a694b8a5))
- **FEAT**: add list and list item converters to enhance element handling. ([fdff6059](https://github.com/devaryakjha/tagflow/commit/fdff6059f8fc6a115e0cfc37db2e5a79c551da4f))
- **FEAT**: enhance selector handling in ElementConverter to support negation. ([e9f04b29](https://github.com/devaryakjha/tagflow/commit/e9f04b29605b58df3f9df77b8304a8367dc5c9e2))
- **FEAT**: improve blockquote styling and add nested style support in Tagflow. ([f408c96e](https://github.com/devaryakjha/tagflow/commit/f408c96e075d5ef7e69f2e049d3d0887fabfc478))
- **FEAT**: enhance blockquote handling and theme styling in Tagflow. ([d25c51d6](https://github.com/devaryakjha/tagflow/commit/d25c51d6d2090bd71ef0143f04b8c33392f96401))
- **FEAT**: add article example and enhance blockquote handling in Tagflow. ([94017d32](https://github.com/devaryakjha/tagflow/commit/94017d32e6ef40199e14a2d4c6274ccfda93daee))
- **FEAT**: enhance Tagflow styling and text handling. ([e6e323a0](https://github.com/devaryakjha/tagflow/commit/e6e323a098b58636f42a0e84e5aa19e8eb828849))
- **FEAT**: enhance text handling and styling in Tagflow. ([5110c930](https://github.com/devaryakjha/tagflow/commit/5110c930c92a96055dcffa62553d677ac463a79b))
- **FEAT**: add support for anchor tags in TextConverter. ([69d5c11b](https://github.com/devaryakjha/tagflow/commit/69d5c11b9de473b979ae5422357b2f0805a8f8d2))
- **FEAT**: enhance TagflowTheme with inline code margin and improved default styles. ([5ecb55c6](https://github.com/devaryakjha/tagflow/commit/5ecb55c6a09828205054f15d8c1a84892c02c864))
- **FEAT**: refactor Tagflow example app by removing GenericExample and adding TypographyExample. ([37da572b](https://github.com/devaryakjha/tagflow/commit/37da572b83d1f74a2bee2fc3a0445f9757678af0))
- **FEAT**: enhance Tagflow example app with improved HTML content and theming options. ([d2f3194d](https://github.com/devaryakjha/tagflow/commit/d2f3194d662284e5aa22e0bcd614461484f7d635))
- **FEAT**: add Makefile for package creation and update README. ([854129af](https://github.com/devaryakjha/tagflow/commit/854129af0ff8e746de719fcba09e1ddd242a0bbe))
- **FEAT**: enhance Tagflow example app with new example and improved theming. ([94455e3c](https://github.com/devaryakjha/tagflow/commit/94455e3caeb74d6aecd7f2eb1ec9d00558b5b622))
- **DOCS**: update documentation properly. ([28323aa9](https://github.com/devaryakjha/tagflow/commit/28323aa9116eba7f58c679cb221cfc7c7616dabd))

## 0.0.1-dev.7

- **DOCS**: updated documentation to reflect the latest changes. ([28323aa9](https://github.com/devaryakjha/tagflow/commit/28323aa9116eba7f58c679cb221cfc7c7616dabd))

## 0.0.1-dev.6

- **REFACTOR**: enhance blockquote handling and styling in ArticleExample and converters. ([f0ea898b](https://github.com/devaryakjha/tagflow/commit/f0ea898b027d948be2a3b1182408de9f683d9794))
- **REFACTOR**: improve whitespace handling and node validation in TagflowParser. ([685f611d](https://github.com/devaryakjha/tagflow/commit/685f611da0ba98d112422d367bb1755025fc15d2))
- **REFACTOR**: simplify StyledContainer by consolidating style application into a single Container. ([f348677f](https://github.com/devaryakjha/tagflow/commit/f348677f380b25494cb0604261d5616d00ec0322))
- **FIX**: relax dart SDK constraints in pubspec.yaml files. ([269ad7f2](https://github.com/devaryakjha/tagflow/commit/269ad7f2be0f7c1ae9846f2a2bb99a17cfb73e93))
- **FIX**: correct parent tag reference in ListItemConverter. ([a85fdc6e](https://github.com/devaryakjha/tagflow/commit/a85fdc6edf7dfea0100efc55c697008e0a5726d0))
- **FIX**: improve whitespace handling in TagflowParser. ([a6e879ea](https://github.com/devaryakjha/tagflow/commit/a6e879ea6b675ac8d0a15d40202ff07231d7b3f4))
- **FEAT**: enhance TagflowOptions and add comprehensive tests for TagflowSelectableOptions. ([c53515ef](https://github.com/devaryakjha/tagflow/commit/c53515ef72719bb9ff260e5c6f5aa2d1ba46973f))
- **FEAT**: add comprehensive tests for ListConverter, TagflowElement, StyleParser, and TagflowTheme. ([b867e392](https://github.com/devaryakjha/tagflow/commit/b867e392cb85bc30443113b434b8419ab34693e4))
- **FEAT**: refactor CodeConverter to extend TextConverter and support additional tags. ([af6fb055](https://github.com/devaryakjha/tagflow/commit/af6fb055f1cf9df87a090ddf5bf0e78ac218e521))
- **FEAT**: enhance TagflowTheme with maxWidth support for code styles. ([19d2c04f](https://github.com/devaryakjha/tagflow/commit/19d2c04f134309e11562d708db4163d650ce40c9))
- **FEAT**: enhance TextConverter to support forced widget spans for specific tags. ([d1497247](https://github.com/devaryakjha/tagflow/commit/d149724717985e1782d123784d1e65a9a694b8a5))
- **FEAT**: add list and list item converters to enhance element handling. ([fdff6059](https://github.com/devaryakjha/tagflow/commit/fdff6059f8fc6a115e0cfc37db2e5a79c551da4f))
- **FEAT**: enhance selector handling in ElementConverter to support negation. ([e9f04b29](https://github.com/devaryakjha/tagflow/commit/e9f04b29605b58df3f9df77b8304a8367dc5c9e2))
- **FEAT**: improve blockquote styling and add nested style support in Tagflow. ([f408c96e](https://github.com/devaryakjha/tagflow/commit/f408c96e075d5ef7e69f2e049d3d0887fabfc478))
- **FEAT**: enhance blockquote handling and theme styling in Tagflow. ([d25c51d6](https://github.com/devaryakjha/tagflow/commit/d25c51d6d2090bd71ef0143f04b8c33392f96401))
- **FEAT**: add article example and enhance blockquote handling in Tagflow. ([94017d32](https://github.com/devaryakjha/tagflow/commit/94017d32e6ef40199e14a2d4c6274ccfda93daee))
- **FEAT**: enhance Tagflow styling and text handling. ([e6e323a0](https://github.com/devaryakjha/tagflow/commit/e6e323a098b58636f42a0e84e5aa19e8eb828849))
- **FEAT**: enhance text handling and styling in Tagflow. ([5110c930](https://github.com/devaryakjha/tagflow/commit/5110c930c92a96055dcffa62553d677ac463a79b))
- **FEAT**: add support for anchor tags in TextConverter. ([69d5c11b](https://github.com/devaryakjha/tagflow/commit/69d5c11b9de473b979ae5422357b2f0805a8f8d2))
- **FEAT**: enhance TagflowTheme with inline code margin and improved default styles. ([5ecb55c6](https://github.com/devaryakjha/tagflow/commit/5ecb55c6a09828205054f15d8c1a84892c02c864))
- **FEAT**: refactor Tagflow example app by removing GenericExample and adding TypographyExample. ([37da572b](https://github.com/devaryakjha/tagflow/commit/37da572b83d1f74a2bee2fc3a0445f9757678af0))
- **FEAT**: enhance Tagflow example app with improved HTML content and theming options. ([d2f3194d](https://github.com/devaryakjha/tagflow/commit/d2f3194d662284e5aa22e0bcd614461484f7d635))
- **FEAT**: add Makefile for package creation and update README. ([854129af](https://github.com/devaryakjha/tagflow/commit/854129af0ff8e746de719fcba09e1ddd242a0bbe))
- **FEAT**: enhance Tagflow example app with new example and improved theming. ([94455e3c](https://github.com/devaryakjha/tagflow/commit/94455e3caeb74d6aecd7f2eb1ec9d00558b5b622))

## 0.0.1-dev.5

- **REFACTOR**: enhance blockquote handling and styling in ArticleExample and converters. ([f0ea898b](https://github.com/devaryakjha/tagflow/commit/f0ea898b027d948be2a3b1182408de9f683d9794))
- **REFACTOR**: improve whitespace handling and node validation in TagflowParser. ([685f611d](https://github.com/devaryakjha/tagflow/commit/685f611da0ba98d112422d367bb1755025fc15d2))
- **REFACTOR**: simplify StyledContainer by consolidating style application into a single Container. ([f348677f](https://github.com/devaryakjha/tagflow/commit/f348677f380b25494cb0604261d5616d00ec0322))
- **REFACTOR**(tests): remove redundant test for empty node creation in element_test.dart. ([42259a51](https://github.com/devaryakjha/tagflow/commit/42259a5171fa463f1d299c0c018987a8b6422da7))
- **REFACTOR**: improved tests. ([5ed3bd53](https://github.com/devaryakjha/tagflow/commit/5ed3bd536748a152ea414e842b561c6570ea7bb8))
- **FIX**: correct parent tag reference in ListItemConverter. ([a85fdc6e](https://github.com/devaryakjha/tagflow/commit/a85fdc6edf7dfea0100efc55c697008e0a5726d0))
- **FIX**: improve whitespace handling in TagflowParser. ([a6e879ea](https://github.com/devaryakjha/tagflow/commit/a6e879ea6b675ac8d0a15d40202ff07231d7b3f4))
- **FIX**: checkout to head branch wasn't working properly. ([431906a0](https://github.com/devaryakjha/tagflow/commit/431906a0eecdcd6d33efd89a75c70a6566b4d9b7))
- **FIX**: changelogs. ([5ba34a8d](https://github.com/devaryakjha/tagflow/commit/5ba34a8d3bc7d02bee0036ee0bac6f37f7f67329))
- **FEAT**: add comprehensive tests for ListConverter, TagflowElement, StyleParser, and TagflowTheme. ([b867e392](https://github.com/devaryakjha/tagflow/commit/b867e392cb85bc30443113b434b8419ab34693e4))
- **FEAT**: refactor CodeConverter to extend TextConverter and support additional tags. ([af6fb055](https://github.com/devaryakjha/tagflow/commit/af6fb055f1cf9df87a090ddf5bf0e78ac218e521))
- **FEAT**: enhance TagflowTheme with maxWidth support for code styles. ([19d2c04f](https://github.com/devaryakjha/tagflow/commit/19d2c04f134309e11562d708db4163d650ce40c9))
- **FEAT**: enhance TextConverter to support forced widget spans for specific tags. ([d1497247](https://github.com/devaryakjha/tagflow/commit/d149724717985e1782d123784d1e65a9a694b8a5))
- **FEAT**: add list and list item converters to enhance element handling. ([fdff6059](https://github.com/devaryakjha/tagflow/commit/fdff6059f8fc6a115e0cfc37db2e5a79c551da4f))
- **FEAT**: enhance selector handling in ElementConverter to support negation. ([e9f04b29](https://github.com/devaryakjha/tagflow/commit/e9f04b29605b58df3f9df77b8304a8367dc5c9e2))
- **FEAT**: improve blockquote styling and add nested style support in Tagflow. ([f408c96e](https://github.com/devaryakjha/tagflow/commit/f408c96e075d5ef7e69f2e049d3d0887fabfc478))
- **FEAT**: enhance blockquote handling and theme styling in Tagflow. ([d25c51d6](https://github.com/devaryakjha/tagflow/commit/d25c51d6d2090bd71ef0143f04b8c33392f96401))
- **FEAT**: add article example and enhance blockquote handling in Tagflow. ([94017d32](https://github.com/devaryakjha/tagflow/commit/94017d32e6ef40199e14a2d4c6274ccfda93daee))
- **FEAT**: enhance Tagflow styling and text handling. ([e6e323a0](https://github.com/devaryakjha/tagflow/commit/e6e323a098b58636f42a0e84e5aa19e8eb828849))
- **FEAT**: enhance text handling and styling in Tagflow. ([5110c930](https://github.com/devaryakjha/tagflow/commit/5110c930c92a96055dcffa62553d677ac463a79b))
- **FEAT**: add support for anchor tags in TextConverter. ([69d5c11b](https://github.com/devaryakjha/tagflow/commit/69d5c11b9de473b979ae5422357b2f0805a8f8d2))
- **FEAT**: enhance TagflowTheme with inline code margin and improved default styles. ([5ecb55c6](https://github.com/devaryakjha/tagflow/commit/5ecb55c6a09828205054f15d8c1a84892c02c864))
- **FEAT**: refactor Tagflow example app by removing GenericExample and adding TypographyExample. ([37da572b](https://github.com/devaryakjha/tagflow/commit/37da572b83d1f74a2bee2fc3a0445f9757678af0))
- **FEAT**: enhance Tagflow example app with improved HTML content and theming options. ([d2f3194d](https://github.com/devaryakjha/tagflow/commit/d2f3194d662284e5aa22e0bcd614461484f7d635))
- **FEAT**: add Makefile for package creation and update README. ([854129af](https://github.com/devaryakjha/tagflow/commit/854129af0ff8e746de719fcba09e1ddd242a0bbe))
- **FEAT**: enhance Tagflow example app with new example and improved theming. ([94455e3c](https://github.com/devaryakjha/tagflow/commit/94455e3caeb74d6aecd7f2eb1ec9d00558b5b622))

## 0.0.1-dev.4

- Inital version after renaming from `html_to_flutter` to `tagflow`.
