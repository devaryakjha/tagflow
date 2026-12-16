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
final markdown = const MarkdownWriter().write(fromMarkdown);
```

`MarkdownWriter` writes a document back as Markdown that the adapter reads
to the same blocks, so content stored as Markdown can be edited through
patches (checking a task, for example) and saved again.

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
`DecodeException` that points at the bad value. Plain spans may be
written as bare strings to keep model output short.

## Patches

A document changes only through a patch based on its revision. It applies
all or nothing and returns a result instead of throwing.

```dart
final result = document.apply(
  DocumentPatch(
    baseRevision: document.revision,
    ops: [
      BlockOp.insert([DividerBlock(id: 'rule')], at: Place.after('intro')),
      BlockOp.move('title', to: Place.end()),
    ],
  ),
);
if (result.isChanged) print(result.value!.revision);
```

A patch for an older revision comes back `stale`, an unknown id `unknown`,
and a change that would break the document, such as a duplicate id,
`invalid`. Patches travel as JSON with `TagflowJson.encodePatch` and
`decodePatch`.
