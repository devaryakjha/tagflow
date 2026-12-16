import 'dart:math';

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

  test('should publish patches that rebuild the document remotely', () async {
    final stream = MarkdownStream();
    final updates = <DocumentUpdate>[];
    final done = stream.updates.forEach(updates.add);
    for (var i = 0; i < _answer.length; i += 5) {
      stream.add(_answer.substring(i, min(i + 5, _answer.length)));
    }
    stream.close();
    await done;

    var remote = TagflowDocument.empty();
    for (final update in updates) {
      final json = TagflowJson.encodePatch(update.patch);
      final result = remote.apply(TagflowJson.decodePatch(json));
      expect(result.isAccepted, isTrue, reason: '$result');
      remote = result.value!;
    }
    expect(remote, stream.document);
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

  test('should close with the text so far when the source fails', () async {
    final stream = MarkdownStream();
    final source = Stream<String>.multi((sink) {
      sink
        ..add('# Partial')
        ..addError(StateError('connection lost'))
        ..close();
    });
    await expectLater(stream.addStream(source), throwsStateError);
    expect(stream.isClosed, isTrue);
    expect(stream.document.blocks.single, isA<HeadingBlock>());
  });
}
