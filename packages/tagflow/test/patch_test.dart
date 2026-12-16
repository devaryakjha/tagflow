import 'package:tagflow/tagflow.dart';
import 'package:test/test.dart';

ParagraphBlock _p(String id, [String text = '']) =>
    ParagraphBlock(id: id, spans: [Span(text)]);

ListItem _item(String id) => ListItem(id: id, children: [_p('$id.p')]);

final _document = TagflowDocument(
  revision: 4,
  blocks: [
    _p('a', 'first'),
    ListBlock(id: 'list', items: [_item('i1'), _item('i2')]),
    _p('b', 'last'),
  ],
);

Result<TagflowDocument> _apply(List<BlockOp> ops, {int base = 4}) =>
    _document.apply(DocumentPatch(baseRevision: base, ops: ops));

List<String> _ids(TagflowDocument document) =>
    document.allBlocks.map((b) => b.id).toList();

void main() {
  test('should apply every op in order and advance the revision once', () {
    final result = _apply([
      BlockOp.replace('a', _p('a', 'edited')),
      BlockOp.insert([_item('i3')], at: Place.end(of: 'list')),
      BlockOp.move('b', to: Place.start()),
      BlockOp.remove('i1'),
    ]);

    expect(result.code, ResultCode.changed);
    final document = result.value!;
    expect(document.revision, 5);
    expect(_ids(document), ['b', 'a', 'list', 'i2', 'i2.p', 'i3', 'i3.p']);
    expect(document.find('a'), _p('a', 'edited'));
  });

  test('should keep untouched blocks as the same instances', () {
    final document = _apply([BlockOp.remove('a')]).value!;
    expect(identical(document.find('list'), _document.find('list')), isTrue);
  });

  group('should reject without changing anything', () {
    for (final (name, ops, base, code) in [
      (
        'a stale base revision',
        <BlockOp>[BlockOp.remove('a')],
        3,
        ResultCode.stale,
      ),
      ('an unknown id', [BlockOp.remove('nope')], 4, ResultCode.unknown),
      (
        'a duplicate id',
        [
          BlockOp.insert([_p('b')], at: Place.end()),
        ],
        4,
        ResultCode.invalid,
      ),
      (
        'a paragraph inside a list',
        [
          BlockOp.insert([_p('x')], at: Place.end(of: 'list')),
        ],
        4,
        ResultCode.invalid,
      ),
      (
        'children for a paragraph',
        [
          BlockOp.insert([_p('x')], at: Place.end(of: 'a')),
        ],
        4,
        ResultCode.invalid,
      ),
      (
        'a move into itself',
        [BlockOp.move('list', to: Place.end(of: 'i1'))],
        4,
        ResultCode.invalid,
      ),
    ]) {
      test(name, () {
        final result = _apply(ops, base: base);
        expect(result.code, code);
        expect(result.value, isNull);
      });
    }
  });

  test('should round-trip a patch through JSON', () {
    final patch = DocumentPatch(
      baseRevision: 4,
      ops: [
        BlockOp.insert([DividerBlock(id: 'd')], at: Place.after('a')),
        BlockOp.move('b', to: Place.before('a')),
      ],
    );
    final decoded = TagflowJson.decodePatch(TagflowJson.encodePatch(patch));
    expect(_document.apply(decoded).value, _document.apply(patch).value);
  });

  test('should reject a patch carrying an invalid block', () {
    expect(
      () => TagflowJson.decodePatch({
        'baseRevision': 0,
        'ops': [
          {
            'op': 'insert',
            'at': {'end': null},
            'nodes': [
              {'type': 'video', 'id': 'v'},
            ],
          },
        ],
      }),
      throwsA(isA<DecodeException>()),
    );
  });

  group('should diff blocks into a patch that rebuilds the target', () {
    final a = _p('a', 'a');
    final b = _p('b', 'b');
    final c = _p('c', 'c');
    for (final (name, before, after) in [
      ('appended and edited', [a, b], [a, _p('b', 'b2'), c]),
      ('removed and inserted first', [a, b], [c, b]),
      ('reordered', [a, b, c], [c, a, b]),
      ('emptied', [a, b], <Block>[]),
    ]) {
      test(name, () {
        final document = TagflowDocument(blocks: before);
        final result = document.apply(
          DocumentPatch(baseRevision: 0, ops: diffBlocks(before, after)),
        );
        expect(result.isAccepted, isTrue, reason: '$result');
        expect(result.value!.blocks, after);
      });
    }
  });
}
