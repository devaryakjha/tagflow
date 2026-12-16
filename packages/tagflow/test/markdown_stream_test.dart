import 'package:tagflow/tagflow.dart';
import 'package:test/test.dart';

const _answer = '''
# Answer

Some **bold** text and a [link](https://example.com).

```dart
void main() {

  print('hi');
}
```

| Name | Value |
| :--- | ---: |
| one | 1 |

- first
- second
  - nested

> [!NOTE]
> A note

Final words.
''';

MarkdownStream streamIn(String markdown, int size) {
  final stream = MarkdownStream();
  for (var start = 0; start < markdown.length; start += size) {
    stream.add(
      markdown.substring(start, (start + size).clamp(0, markdown.length)),
    );
  }
  return stream;
}

void main() {
  test('should keep finished blocks and their instances as text arrives', () {
    final stream = MarkdownStream()..add('# Title\n\nfirst para\n\nsec');
    final heading = stream.document.find('b0');
    final paragraph = stream.document.find('b1');
    expect(heading, isA<HeadingBlock>());

    stream.add('ond paragraph\n\n- item');
    expect(stream.document.find('b0'), same(heading));
    expect(stream.document.find('b1'), same(paragraph));
    expect(stream.document.blocks.map((b) => b.id), ['b0', 'b1', 'b2', 'b3']);
  });

  test('should hold back a trailing list marker', () {
    final stream = MarkdownStream()..add('intro\n\n-');
    expect(stream.document.blocks, hasLength(1));
    stream.add(' item');
    expect(stream.document.blocks.last, isA<ListBlock>());
  });

  test('should publish one revision per update with changed ids', () async {
    final stream = MarkdownStream();
    final updates = <MarkdownStreamUpdate>[];
    final done = stream.updates.forEach(updates.add);
    stream
      ..add('a\n\n')
      ..add('b')
      ..close();
    await done;

    expect(updates.map((u) => u.document.revision), [1, 2, 3]);
    expect(updates[1].changedIds, ['b1']);
    expect(updates.last.isClosed, isTrue);
    expect(() => stream.add('x'), throwsStateError);
  });

  test('should close to the same blocks as a one-shot parse', () {
    final stream = streamIn(_answer, 7)..close();
    expect(
      stream.document.blocks,
      const MarkdownAdapter().parse(_answer).blocks,
    );
  });

  test('should not depend on chunk boundaries', () {
    final expected = const MarkdownAdapter().parse(_answer).blocks;
    for (final size in [1, 3, 64]) {
      final stream = streamIn(_answer, size);
      // The open document already matches, apart from the last block.
      expect(stream.document.blocks.take(6), expected.take(6), reason: '$size');
      stream.close();
      expect(stream.document.blocks, expected, reason: '$size');
    }
  });
}
