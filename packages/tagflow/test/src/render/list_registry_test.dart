import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tagflow/tagflow.dart';

void main() {
  for (final override in [false, true]) {
    testWidgets('should use the ${override ? 'app' : 'extension'} list item '
        'builder inside a list', (tester) async {
      final extension = TagflowComponentRegistry.components(
        components: {
          TagflowNodeKind.listItem: (context, node) => Text('ext ${node.id}'),
        },
      );
      var taps = 0;
      final registry = TagflowComponentRegistry(
        extensions: [extension],
        overrides: {
          if (override)
            TagflowNodeKind.listItem: (context, node) => Text('app ${node.id}'),
        },
      );
      final document = TagflowDocument.validated(
        id: 'doc',
        children: [
          TagflowDocumentNode.list(
            id: 'list',
            ordered: true,
            children: [TagflowDocumentNode.listItem(id: 'item')],
          ),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Tagflow.document(
            document,
            registry: registry,
            viewOptions: TagflowViewOptions(
              nodeTapCallback: (details) {
                expect(details.node.id, 'item');
                taps++;
              },
              tapTargetKinds: const {TagflowNodeKind.listItem},
            ),
          ),
        ),
      );
      final item = find.text(override ? 'app item' : 'ext item');
      expect(item, findsOneWidget);
      expect(find.text('1.'), findsNothing);
      await tester.tap(item);
      expect(taps, 1);
    });
  }

  testWidgets('should renumber retained items after inserting a sibling', (
    tester,
  ) async {
    final document = TagflowDocument.validated(
      id: 'doc',
      children: [
        TagflowDocumentNode.list(
          id: 'list',
          ordered: true,
          startIndex: 7,
          children: [
            TagflowDocumentNode.listItem(id: 'old'),
            TagflowDocumentNode.listItem(id: 'task', checked: true),
          ],
        ),
      ],
    );
    Future<void> render(TagflowDocument value) =>
        tester.pumpWidget(MaterialApp(home: Tagflow.document(value)));
    await render(document);
    expect(find.text('7.'), findsOneWidget);
    await render(
      document.applyPatch(
        TagflowDocumentPatch.insertBefore(
          siblingNodeId: 'old',
          nodes: [TagflowDocumentNode.listItem(id: 'new')],
        ),
      ),
    );
    expect(find.text('7.'), findsOneWidget);
    expect(find.text('8.'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('old')), findsOneWidget);
    expect(find.text('9.'), findsNothing);
    expect(find.text('☑'), findsOneWidget);
  });
}
