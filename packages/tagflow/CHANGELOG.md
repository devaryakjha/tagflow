# Changelog

## Unreleased

- `MarkdownWriter` writes a document as Markdown that `MarkdownAdapter`
  reads back to the same blocks.

## 1.0.0-dev.0

- Rebuilt as a pure Dart document model: a sealed `Block` hierarchy with
  flat `Span` text, one strict JSON wire format, a `ContentPolicy`, a
  Markdown adapter with streaming, and an HTML adapter in
  `package:tagflow/html.dart`. Rendering moved to `tagflow_flutter`.
- Tree patches (`DocumentPatch`, `BlockOp`) with a base revision, built on
  kiso. `MarkdownStream` publishes one patch per update.
- `diffBlocks` turns any rebuilt block list into patch ops, and
  `DocumentUpdate` is the update type every producer can publish.
- `TagflowJson.decodeBlocks(assignIds: true)` gives id-less model output
  positional ids.
- `MarkdownStream.addStream` closes the stream when its source fails.
- Removed the legacy converter pipeline, the CSS-like style parser,
  `TagflowOptions` and the separate native block model. The `0.0.x` line
  stays on the `stable` branch.

Earlier releases are listed on the `stable` and `main` branches.
