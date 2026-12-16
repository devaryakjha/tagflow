import 'package:tagflow/tagflow.dart';
import 'package:test/test.dart';

void main() {
  final document = TagflowDocument(
    revision: 2,
    blocks: [
      HeadingBlock(id: 'h', level: 1, spans: [Span('Title')]),
      ParagraphBlock(
        id: 'p',
        spans: [
          Span('plain '),
          Span('bold', marks: const {Mark.strong}),
          Span('link', link: Uri.parse('https://example.com')),
        ],
      ),
      ListBlock(
        id: 'l',
        ordered: true,
        start: 3,
        items: [
          ListItem(
            id: 'i',
            checked: true,
            children: [
              ParagraphBlock(id: 'ip', spans: [Span('done')]),
            ],
          ),
        ],
      ),
      QuoteBlock(
        id: 'q',
        children: [DividerBlock(id: 'd')],
      ),
      CalloutBlock(
        id: 'c',
        tone: CalloutTone.warning,
        title: [Span('Careful')],
        children: const [],
      ),
      DisclosureBlock(
        id: 'ds',
        summary: [Span('More')],
        initiallyExpanded: true,
        children: [CodeBlock(id: 'code', text: 'x = 1', language: 'dart')],
      ),
      ImageBlock(id: 'img', url: Uri.parse('https://e.com/a.png'), alt: 'A'),
      TableBlock(
        id: 't',
        columns: const [ColumnAlignment.start, ColumnAlignment.end],
        headerRows: 1,
        rows: [
          [
            TableCell.text(id: 'c1', spans: [Span('Name')]),
            TableCell.text(id: 'c2', spans: [Span('Count')]),
          ],
        ],
      ),
      EmbedBlock(
        id: 'e',
        type: 'acme.chart@1',
        attributes: const {
          'points': [1, 2.5, null],
        },
      ),
    ],
  );

  test('should round-trip every block type through JSON', () {
    final json = TagflowJson.encodeDocument(document);
    expect(TagflowJson.decodeDocument(json), document);
  });

  test('should write plain spans as bare strings', () {
    final json = TagflowJson.encodeSpans([Span('a'), Span('b')]);
    expect(json, ['a', 'b']);
  });

  test('should assign positional ids to blocks that leave them out', () {
    final blocks = TagflowJson.decodeBlocks([
      {
        'type': 'paragraph',
        'spans': ['a'],
      },
      {
        'type': 'quote',
        'children': [
          {'type': 'divider'},
          {'type': 'divider', 'id': 'kept'},
        ],
      },
    ], assignIds: true);
    expect(TagflowDocument(blocks: blocks).allBlocks.map((b) => b.id), [
      'b0',
      'b1',
      'b1.0',
      'kept',
    ]);
  });

  group('should reject', () {
    Map<String, Object?> envelope(List<Object?> blocks) => {
      'format': 'tagflow.document',
      'version': 1,
      'body': {'blocks': blocks},
    };

    void rejects(Object? json, String path) => expect(
      () => TagflowJson.decodeDocument(json),
      throwsA(isA<DecodeException>().having((e) => e.path, 'path', path)),
    );

    test('an unknown version', () {
      rejects({...envelope([]), 'version': 2}, '/version');
    });

    test('an unknown block type', () {
      rejects(
        envelope([
          {'type': 'video', 'id': 'v'},
        ]),
        '/body/blocks/0/type',
      );
    });

    test('an unknown mark', () {
      rejects(
        envelope([
          {
            'type': 'paragraph',
            'id': 'p',
            'spans': [
              {
                'text': 'x',
                'marks': ['blink'],
              },
            ],
          },
        ]),
        '/body/blocks/0/spans/0/marks/0',
      );
    });

    test('duplicate ids', () {
      rejects(
        envelope([
          {'type': 'divider', 'id': 'a'},
          {'type': 'divider', 'id': 'a'},
        ]),
        '/body',
      );
    });

    test('a non-item inside a list', () {
      rejects(
        envelope([
          {
            'type': 'list',
            'id': 'l',
            'items': [
              {'type': 'divider', 'id': 'd'},
            ],
          },
        ]),
        '/body/blocks/0/items/0',
      );
    });
  });
}
