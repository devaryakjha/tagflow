import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' hide TableCell;
import 'package:flutter_test/flutter_test.dart';
import 'package:tagflow/tagflow.dart';
import 'package:tagflow_flutter/tagflow_flutter.dart';

Future<void> _pump(
  WidgetTester tester,
  List<Block> blocks, {
  ValueChanged<Uri>? onLink,
}) => tester.pumpWidget(
  WidgetsApp(
    color: const Color(0xFFFFFFFF),
    // A page that lays the view out at its own height, as a screen does.
    builder: (context, _) => Semantics(
      explicitChildNodes: true,
      child: Align(
        alignment: Alignment.topLeft,
        child: TagflowView(
          document: TagflowDocument(blocks: blocks),
          onLink: onLink,
        ),
      ),
    ),
  ),
);

ParagraphBlock _p(String id, String text) =>
    ParagraphBlock(id: id, spans: [Span(text)]);

void main() {
  testWidgets('should expose headings as headers with their level', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, [
      HeadingBlock(id: 'h', level: 2, spans: [Span('Overview')]),
    ]);

    final node = tester.getSemantics(find.text('Overview', findRichText: true));
    expect(node, matchesSemantics(label: 'Overview', isHeader: true));
    expect(node.getSemanticsData().headingLevel, 2);
    handle.dispose();
  });

  testWidgets('should announce list item positions and task state', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, [
      ListBlock(
        id: 'l',
        items: [
          ListItem(id: 'a', checked: true, children: [_p('pa', 'Done')]),
          ListItem(id: 'b', checked: false, children: [_p('pb', 'Todo')]),
        ],
      ),
    ]);

    SemanticsFinder byRole(SemanticsRole role) =>
        find.semantics.byPredicate((node) => node.role == role);
    expect(byRole(SemanticsRole.list), findsOne);
    final items = byRole(SemanticsRole.listItem).evaluate().toList();
    expect(
      items.first,
      matchesSemantics(
        label: 'Item 1 of 2\nDone',
        hasCheckedState: true,
        isChecked: true,
      ),
    );
    expect(
      items.last,
      matchesSemantics(label: 'Item 2 of 2\nTodo', hasCheckedState: true),
    );
    handle.dispose();
  });

  testWidgets('should label images with alt and skip decorative ones', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, [
      ImageBlock(id: 'a', url: Uri.parse('https://x.test/a.png'), alt: 'Map'),
      ImageBlock(id: 'b', url: Uri.parse('https://x.test/b.png')),
    ]);

    final images = find.semantics.byFlag(SemanticsFlag.isImage);
    expect(images, findsOne);
    expect(images.evaluate().single.label, 'Map');
    handle.dispose();
  });

  testWidgets('should expose links with their text', (tester) async {
    final handle = tester.ensureSemantics();
    final tapped = <Uri>[];
    await _pump(tester, onLink: tapped.add, [
      ParagraphBlock(
        id: 'p',
        spans: [
          Span('Read '),
          Span('the docs', link: Uri.parse('https://example.com')),
        ],
      ),
    ]);

    final link = find.semantics.byFlag(SemanticsFlag.isLink);
    expect(link, findsOne);
    expect(link.evaluate().single.label, 'the docs');
    tester.semantics.tap(link);
    expect(tapped, [Uri.parse('https://example.com')]);
    handle.dispose();
  });

  testWidgets('should expose disclosures as buttons with expanded state', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, [
      DisclosureBlock(
        id: 'd',
        summary: [Span('Details')],
        children: [_p('p', 'Body')],
      ),
    ]);

    Matcher toggle({required bool expanded}) => matchesSemantics(
      label: 'Details',
      isButton: true,
      hasExpandedState: true,
      isExpanded: expanded,
      isFocusable: true,
      hasTapAction: true,
      hasFocusAction: true,
    );
    final summary = find.text('Details', findRichText: true);
    expect(tester.getSemantics(summary), toggle(expanded: false));

    tester.semantics.tap(find.semantics.byLabel('Details'));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(summary), toggle(expanded: true));
    handle.dispose();
  });

  testWidgets('should read code as text and skip dividers', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, [
      CodeBlock(id: 'c', text: 'print(1);'),
      DividerBlock(id: 'hr'),
      _p('p', 'After'),
    ]);

    expect(find.semantics.byLabel('print(1);'), findsOne);
    final labels = <String>[];
    void walk(SemanticsNode node) {
      if (node.label.isNotEmpty) labels.add(node.label);
      node.visitChildren((child) {
        walk(child);
        return true;
      });
    }

    walk(
      tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!,
    );
    expect(labels, ['print(1);', 'After']);
    handle.dispose();
  });
}
