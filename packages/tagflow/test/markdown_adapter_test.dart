import 'package:tagflow/tagflow.dart';
import 'package:test/test.dart';

List<Block> parse(
  String markdown, [
  ContentPolicy policy = const ContentPolicy(),
]) => MarkdownAdapter(policy: policy).parse(markdown).blocks;

void main() {
  final cases = <String, (String, List<Block>)>{
    'heading': (
      '## Title',
      [
        HeadingBlock(id: 'b0', level: 2, spans: [Span('Title')]),
      ],
    ),
    'inline marks, links and hard breaks': (
      'a **b _c_** ~~d~~ `e` [f](https://x.dev)  \ng',
      [
        ParagraphBlock(
          id: 'b0',
          spans: [
            Span('a '),
            Span('b ', marks: const {Mark.strong}),
            Span('c', marks: const {Mark.strong, Mark.emphasis}),
            Span(' '),
            Span('d', marks: const {Mark.strikethrough}),
            Span(' '),
            Span('e', marks: const {Mark.code}),
            Span(' '),
            Span('f', link: Uri.parse('https://x.dev')),
            Span('\ng'),
          ],
        ),
      ],
    ),
    'ordered task list with a nested list': (
      '3. [x] done\n   - child\n4. [ ] todo',
      [
        ListBlock(
          id: 'b0',
          ordered: true,
          start: 3,
          items: [
            ListItem(
              id: 'b0.0',
              checked: true,
              children: [
                ParagraphBlock(id: 'b0.0.0', spans: [Span('done')]),
                ListBlock(
                  id: 'b0.0.1',
                  items: [
                    ListItem(
                      id: 'b0.0.1.0',
                      children: [
                        ParagraphBlock(
                          id: 'b0.0.1.0.0',
                          spans: [Span('child')],
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            ListItem(
              id: 'b0.1',
              checked: false,
              children: [
                ParagraphBlock(id: 'b0.1.0', spans: [Span('todo')]),
              ],
            ),
          ],
        ),
      ],
    ),
    'block quote': (
      '> quoted',
      [
        QuoteBlock(
          id: 'b0',
          children: [
            ParagraphBlock(id: 'b0.0', spans: [Span('quoted')]),
          ],
        ),
      ],
    ),
    'GitHub alert': (
      '> [!WARNING]\n> careful',
      [
        CalloutBlock(
          id: 'b0',
          tone: CalloutTone.warning,
          children: [
            ParagraphBlock(id: 'b0.0', spans: [Span('careful')]),
          ],
        ),
      ],
    ),
    'fenced and indented code': (
      '```dart\nvar a = 1 < 2;\n```\n\n    plain',
      [
        CodeBlock(id: 'b0', text: 'var a = 1 < 2;', language: 'dart'),
        CodeBlock(id: 'b1', text: 'plain'),
      ],
    ),
    'thematic break': ('---', [DividerBlock(id: 'b0')]),
    'image hoisted out of a paragraph': (
      'before ![cat](https://x.dev/cat.png) after',
      [
        ParagraphBlock(id: 'b0', spans: [Span('before')]),
        ImageBlock(
          id: 'b0.1',
          url: Uri.parse('https://x.dev/cat.png'),
          alt: 'cat',
        ),
        ParagraphBlock(id: 'b0.2', spans: [Span('after')]),
      ],
    ),
    'table with alignments': (
      '| a | b | c |\n|:--|:-:|--:|\n| 1 | **2** | 3 |',
      [
        TableBlock(
          id: 'b0',
          columns: const [
            ColumnAlignment.start,
            ColumnAlignment.center,
            ColumnAlignment.end,
          ],
          headerRows: 1,
          rows: [
            [
              TableCell.text(id: 'b0.0.0', spans: [Span('a')]),
              TableCell.text(id: 'b0.0.1', spans: [Span('b')]),
              TableCell.text(id: 'b0.0.2', spans: [Span('c')]),
            ],
            [
              TableCell.text(id: 'b0.1.0', spans: [Span('1')]),
              TableCell.text(
                id: 'b0.1.1',
                spans: [
                  Span('2', marks: const {Mark.strong}),
                ],
              ),
              TableCell.text(id: 'b0.1.2', spans: [Span('3')]),
            ],
          ],
        ),
      ],
    ),
    'raw HTML dropped': (
      '<div>x</div>\n\nhi <b>there</b>',
      [
        ParagraphBlock(id: 'b1', spans: [Span('hi there')]),
      ],
    ),
    'empty input': ('', <Block>[]),
  };

  for (final MapEntry(key: name, value: (markdown, expected))
      in cases.entries) {
    test('should parse $name', () => expect(parse(markdown), expected));
  }

  test('should keep the text of a rejected javascript: link', () {
    expect(parse('[click](javascript:alert(1)) me'), [
      ParagraphBlock(id: 'b0', spans: [Span('click me')]),
    ]);
  });

  test('should drop a data: image or keep a placeholder', () {
    const markdown = '![x](data:image/png;base64,AA)';
    expect(parse(markdown), isEmpty);
    expect(parse(markdown, const ContentPolicy(keepPlaceholders: true)), [
      EmbedBlock(
        id: 'b0',
        type: EmbedBlock.unsupported,
        attributes: const {'source': 'image'},
      ),
    ]);
  });

  test('should apply the depth and block limits', () {
    final deep = parse('> > > deep', const ContentPolicy(maxDepth: 2));
    expect((deep.single as QuoteBlock).children.single, isA<QuoteBlock>());
    expect((deep.single.children.single as QuoteBlock).children, isEmpty);
    expect(
      parse('a\n\nb\n\nc', const ContentPolicy(maxBlocks: 2)),
      hasLength(2),
    );
  });
}
