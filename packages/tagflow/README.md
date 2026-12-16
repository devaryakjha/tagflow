# tagflow

A typed rich content document for Dart. Content is an immutable list of
blocks (paragraphs, headings, lists, quotes, callouts, disclosures, code,
images, tables, dividers and namespaced embeds), each with a stable id. Text
is a flat list of spans with marks and links.

`tagflow` is pure Dart, so servers, CLIs and model pipelines can build,
validate and send documents without Flutter. Render them with
[`tagflow_flutter`](../tagflow_flutter).

> This is the `1.0` rebuild, in development on the `rebuild` branch. The
> `0.0.x` HTML renderer stays on the `stable` branch.

## Build a document

```dart
import 'package:tagflow/tagflow.dart';

final document = TagflowDocument(
  blocks: [
    HeadingBlock(id: 'title', level: 1, spans: [Span('Release notes')]),
    ParagraphBlock(
      id: 'intro',
      spans: [
        Span('Read the '),
        Span('guide', link: Uri.parse('https://example.com/guide')),
        Span(' first.', marks: {Mark.strong}),
      ],
    ),
  ],
);
```

Every renderer, adapter and codec handles the same sealed set of blocks, so a
`switch` over a `Block` is exhaustive. Content that is not built in arrives as
an `EmbedBlock` with a namespaced type such as `acme.chart@1`.

## Adapters

```dart
final fromMarkdown = const MarkdownAdapter().parse('# Hello\n\n- [x] done');
```

`package:tagflow/html.dart` adds `HtmlAdapter`. Both run every link and image
through a `ContentPolicy`: only `http`, `https` and `mailto` links, no `data:`
images and bounded size by default.

`MarkdownStream` parses Markdown as it arrives, for example from a model. It
re-parses only the open tail, so finished blocks keep their ids and never
change.

## JSON

The JSON form is the native wire format; there is no separate transport
model.

```dart
final json = TagflowJson.encodeDocument(document);
final decoded = const ContentPolicy().apply(TagflowJson.decodeDocument(json));
```

Decoding is strict: an unknown block type, mark or version fails with a
`TagflowFormatException` that points at the bad value. Plain spans may be
written as bare strings to keep model output short.
