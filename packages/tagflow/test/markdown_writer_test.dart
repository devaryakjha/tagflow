import 'package:tagflow/tagflow.dart';
import 'package:test/test.dart';

const _adapter = MarkdownAdapter();
const _writer = MarkdownWriter();

void main() {
  group('MarkdownWriter', () {
    const samples = {
      'text':
          '# Title *one*\n\nPlain, **bold *both* bold**, ~~gone~~ and '
          '`co`de` [a **link**](https://example.com/a(b)).\n\n'
          'Line one  \nline two with 5 * 3 < 4 & [x] _y_ |z|',
      'escapes': '\\# not a heading\n\n1\\. not a list\n\n\\- nor this',
      'lists': '- [ ] open\n- [x] done\n  - nested\n\n3. three\n4. four',
      'loose list': '- first\n\n  more\n- second',
      'quote and alert': '> quoted\n>\n> - item\n\n> [!WARNING]\n> careful',
      'code': '```dart\nfinal a = "```";\n```\n\n---\n\n![a cat](https://x.io/c.png)',
      'table': '| a | b |\n| :-: | --: |\n| 1 | **2** |',
    };
    for (final MapEntry(key: name, value: markdown) in samples.entries) {
      test('should round trip $name', () {
        final document = _adapter.parse(markdown);
        final written = _writer.write(document);
        expect(
          _adapter.parse(written).blocks,
          document.blocks,
          reason: written,
        );
      });
    }

    test('should save a checked task', () {
      final document = _adapter.parse('- [ ] ship\n- [ ] sleep');
      final item = (document.blocks.single as ListBlock).items.first;
      final patch = DocumentPatch(
        baseRevision: 0,
        ops: [
          BlockOp.replace(
            item.id,
            ListItem(id: item.id, checked: true, children: item.children),
          ),
        ],
      );
      final next = document.apply(patch).value!;
      expect(_writer.write(next), '- [x] ship\n- [ ] sleep\n');
    });

    test('should write an empty document as empty text', () {
      expect(_writer.write(TagflowDocument(blocks: const [])), '');
    });
  });
}
