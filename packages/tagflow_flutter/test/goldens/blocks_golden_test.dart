@Tags(['golden'])
library;

import 'package:flutter/widgets.dart' hide TableCell;
import 'package:flutter_test/flutter_test.dart';
import 'package:tagflow/tagflow.dart';
import 'package:tagflow_flutter/tagflow_flutter.dart';

final _document = TagflowDocument(
  blocks: [
    HeadingBlock(id: 'h1', level: 1, spans: [Span('Release notes')]),
    HeadingBlock(id: 'h3', level: 3, spans: [Span('What changed')]),
    ParagraphBlock(
      id: 'p',
      spans: [
        Span('Plain, '),
        Span('strong', marks: const {Mark.strong}),
        Span(', '),
        Span('emphasis', marks: const {Mark.emphasis}),
        Span(', '),
        Span('code', marks: const {Mark.code}),
        Span(', '),
        Span('struck', marks: const {Mark.strikethrough}),
        Span(' and a '),
        Span('link', link: Uri.parse('https://example.com')),
        Span('. H'),
        Span('2', marks: const {Mark.subscript}),
        Span('O.'),
      ],
    ),
    ListBlock(
      id: 'ul',
      items: [
        ListItem(
          id: 'ul.1',
          children: [
            ParagraphBlock(id: 'ul.1.p', spans: [Span('Bullet')]),
            ListBlock(
              id: 'ol',
              ordered: true,
              start: 3,
              items: [
                ListItem(
                  id: 'ol.1',
                  children: [
                    ParagraphBlock(id: 'ol.1.p', spans: [Span('Numbered')]),
                  ],
                ),
              ],
            ),
          ],
        ),
        ListItem(
          id: 'ul.2',
          checked: true,
          children: [
            ParagraphBlock(id: 'ul.2.p', spans: [Span('Done task')]),
          ],
        ),
        ListItem(
          id: 'ul.3',
          checked: false,
          children: [
            ParagraphBlock(id: 'ul.3.p', spans: [Span('Open task')]),
          ],
        ),
      ],
    ),
    QuoteBlock(
      id: 'q',
      children: [
        ParagraphBlock(id: 'q.p', spans: [Span('A quoted line.')]),
      ],
    ),
    for (final tone in CalloutTone.values)
      CalloutBlock(
        id: 'c.${tone.name}',
        tone: tone,
        children: [
          ParagraphBlock(id: 'c.${tone.name}.p', spans: [Span('Callout')]),
        ],
      ),
    DisclosureBlock(
      id: 'd',
      summary: [Span('Expanded details')],
      initiallyExpanded: true,
      children: [
        ParagraphBlock(id: 'd.p', spans: [Span('Hidden content')]),
      ],
    ),
    CodeBlock(id: 'code', text: 'void main() {\n  print("hi");\n}'),
    ImageBlock(id: 'img', url: Uri.parse('https://x.test/a.png'), alt: 'Alt'),
    DividerBlock(id: 'hr'),
    TableBlock(
      id: 't',
      headerRows: 1,
      columns: const [ColumnAlignment.start, ColumnAlignment.end],
      rows: [
        [
          TableCell.text(id: 't.a', spans: [Span('Name')]),
          TableCell.text(id: 't.b', spans: [Span('Count')]),
        ],
        [
          TableCell.text(id: 't.c', spans: [Span('Apples')]),
          TableCell.text(id: 't.d', spans: [Span('3')]),
        ],
      ],
    ),
    EmbedBlock(id: 'u', type: EmbedBlock.unsupported),
  ],
);

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('should render every block type in ${brightness.name} mode', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(600, 1500)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          debugShowCheckedModeBanner: false,
          builder: (context, _) => ColoredBox(
            key: const Key('page'),
            color: brightness == Brightness.dark
                ? const Color(0xFF0D1117)
                : const Color(0xFFFFFFFF),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TagflowView(
                theme: TagflowTheme.fallback(brightness: brightness),
                document: _document,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byKey(const Key('page')),
        matchesGoldenFile('baselines/blocks_${brightness.name}.png'),
      );
    });
  }
}
