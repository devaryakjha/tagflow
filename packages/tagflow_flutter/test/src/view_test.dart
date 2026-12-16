// Tests host the view in a MaterialApp, which still lives in the deprecated
// material library on Flutter 3.50 (see lib/src/theme.dart).
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart' hide TableCell;
import 'package:flutter_test/flutter_test.dart';
import 'package:tagflow/tagflow.dart';
import 'package:tagflow_flutter/tagflow_flutter.dart';

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

TagflowDocument _doc(List<Block> blocks) => TagflowDocument(blocks: blocks);

ParagraphBlock _p(String id, String text) =>
    ParagraphBlock(id: id, spans: [Span(text)]);

void main() {
  group('TagflowRegistry', () {
    final heading = HeadingBlock(id: 'h', level: 1, spans: [Span('Title')]);

    testWidgets('should prefer overrides over extensions over built-ins', (
      tester,
    ) async {
      final extension = const TagflowRegistry().override<HeadingBlock>(
        (context, block) => const Text('extension'),
      );

      await tester.pumpWidget(_app(TagflowView(document: _doc([heading]))));
      expect(find.text('Title'), findsOneWidget);

      await tester.pumpWidget(
        _app(
          TagflowView(
            document: _doc([heading]),
            registry: TagflowRegistry(extensions: [extension]),
          ),
        ),
      );
      expect(find.text('extension'), findsOneWidget);

      await tester.pumpWidget(
        _app(
          TagflowView(
            document: _doc([heading]),
            registry: TagflowRegistry(extensions: [extension])
                .override<HeadingBlock>(
                  (context, block) => const Text('override'),
                ),
          ),
        ),
      );
      expect(find.text('override'), findsOneWidget);
      expect(find.text('extension'), findsNothing);
    });

    testWidgets('should render nested blocks through the registry', (
      tester,
    ) async {
      final registry = const TagflowRegistry().override<ParagraphBlock>(
        (context, block) => Text('custom ${plainText(block.spans)}'),
      );
      await tester.pumpWidget(
        _app(
          TagflowView(
            registry: registry,
            document: _doc([
              QuoteBlock(
                id: 'q',
                children: [
                  ListBlock(
                    id: 'l',
                    items: [
                      ListItem(id: 'i', children: [_p('p', 'deep')]),
                    ],
                  ),
                ],
              ),
            ]),
          ),
        ),
      );

      expect(find.text('custom deep'), findsOneWidget);
    });

    testWidgets('should build embeds by type and others with the fallback', (
      tester,
    ) async {
      final registry = const TagflowRegistry()
          .withEmbeds({
            'acme.chart': (context, block) =>
                Text('chart ${block.attributes['title']}'),
          })
          .withFallback((context, block) => const Text('fallback'));
      await tester.pumpWidget(
        _app(
          TagflowView(
            registry: registry,
            document: _doc([
              EmbedBlock(
                id: 'e1',
                type: 'acme.chart',
                attributes: const {'title': 'Sales'},
              ),
              EmbedBlock(id: 'e2', type: 'acme.map'),
            ]),
          ),
        ),
      );

      expect(find.text('chart Sales'), findsOneWidget);
      expect(find.text('fallback'), findsOneWidget);
    });

    testWidgets(
      'should label placeholders and hide unknown embeds by default',
      (tester) async {
        await tester.pumpWidget(
          _app(
            TagflowView(
              document: _doc([
                EmbedBlock(id: 'e1', type: EmbedBlock.unsupported),
                EmbedBlock(id: 'e2', type: 'acme.map'),
              ]),
            ),
          ),
        );

        expect(find.text('Unsupported content'), findsOneWidget);
      },
    );
  });

  group('TagflowView', () {
    testWidgets('should call onLink when a link is tapped', (tester) async {
      final tapped = <Uri>[];
      await tester.pumpWidget(
        _app(
          TagflowView(
            onLink: tapped.add,
            document: _doc([
              ParagraphBlock(
                id: 'p',
                spans: [Span('Docs', link: Uri.parse('https://example.com'))],
              ),
            ]),
          ),
        ),
      );

      await tester.tapOnText(find.textRange.ofSubstring('Docs'));
      expect(tapped, [Uri.parse('https://example.com')]);
    });

    testWidgets('should keep block state across document updates', (
      tester,
    ) async {
      TagflowDocument doc(String text) => _doc([
        _p('intro', text),
        DisclosureBlock(
          id: 'd',
          summary: [Span('More')],
          children: [_p('hidden', 'Hidden')],
        ),
      ]);

      await tester.pumpWidget(_app(TagflowView(document: doc('One'))));
      await tester.tap(find.text('More', findRichText: true));
      await tester.pumpAndSettle();
      expect(find.text('Hidden', findRichText: true), findsOneWidget);

      await tester.pumpWidget(_app(TagflowView(document: doc('Two'))));
      await tester.pumpAndSettle();
      expect(find.text('Two', findRichText: true), findsOneWidget);
      expect(find.text('Hidden', findRichText: true), findsOneWidget);
    });

    testWidgets('should scale font sizes once in nested blocks', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: TagflowView(
              theme: TagflowTheme.fromTheme(ThemeData())
                  .copyWith(paragraphStyle: const TextStyle(fontSize: 10)),
              document: _doc([
                QuoteBlock(id: 'q', children: [_p('p', 'Nested')]),
              ]),
            ),
          ),
        ),
      );

      final rich = tester.widget<RichText>(
        find.text('Nested', findRichText: true),
      );
      expect(rich.textScaler, TextScaler.noScaling);
      double? size;
      rich.text.visitChildren((span) {
        if (span is TextSpan && span.text == 'Nested') {
          size = span.style?.fontSize;
        }
        return true;
      });
      expect(size, 20);
    });
  });

  testWidgets('should render each update of a stream view', (tester) async {
    final stream = MarkdownStream();
    await tester.pumpWidget(_app(TagflowStreamView(updates: stream.updates)));

    stream.add('First paragraph.\n\n');
    await tester.pump();
    expect(find.text('First paragraph.'), findsOneWidget);

    stream
      ..add('Second.')
      ..close();
    await tester.pump();
    expect(find.text('Second.'), findsOneWidget);
  });
}
