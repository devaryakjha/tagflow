import 'dart:async';

import 'package:collection/collection.dart';
import 'package:kiso/kiso.dart' show Place;
import 'package:meta/meta.dart';
import 'package:tagflow/src/adapters/markdown.dart';
import 'package:tagflow/src/model/blocks.dart';
import 'package:tagflow/src/model/document.dart';
import 'package:tagflow/src/patch/patch.dart';

/// How many split points one update tries before giving up on committing.
const _maxCommitAttempts = 3;

final _blankLine = RegExp(r'^\s*$');
final _fenceOpen = RegExp('^ {0,3}(`{3,}|~{3,})');
final _pipeRow = RegExp(r'^ {0,3}\|');
final _delimiterRow = RegExp(r'^ {0,3}[|:\- \t]+\r?$');

// A trailing line that may still turn into block structure (list marker,
// heading marker, setext underline, thematic break, block quote, alert
// marker or fence) once more text arrives. Showing it early would flash a
// paragraph that changes kind on the next chunk.
final _structuralPrefix = RegExp(
  r'^ {0,3}(?:[-+*=_#>~`:| \t]*|\d{1,9}[.)]?[ \t]*|(?:`{3,}|~{3,})[^`]*'
  r'|>[ \t]*\[!?[A-Za-z]*\]?[ \t]*)$',
);
final _fenceCharsOnly = RegExp(r'^ {0,3}(?:`+|~+)[ \t]*$');

/// One update published by [MarkdownStream.updates].
@immutable
final class MarkdownStreamUpdate {
  /// Creates an update.
  const MarkdownStreamUpdate({
    required this.document,
    required this.patch,
    required this.isClosed,
  });

  /// The document after this update.
  final TagflowDocument document;

  /// The patch that turned the previous document into [document]. Send it
  /// to a remote renderer instead of the whole document. Blocks it does not
  /// touch are the same instances as before.
  ///
  /// Empty only for the final update when closing changed nothing.
  final DocumentPatch patch;

  /// Whether this is the final update, published by [MarkdownStream.close].
  final bool isClosed;
}

/// Builds a [TagflowDocument] from Markdown that arrives in chunks, such as
/// an AI answer streamed token by token.
///
/// Append text with [add] (or [addStream]) and call [close] when the source
/// is done. [document] always holds the current document, and [updates]
/// publishes one [MarkdownStreamUpdate], with its [DocumentPatch], per
/// change. Each update advances the document's revision by one.
///
/// Only the open tail of the text is re-parsed. A top-level block is
/// committed once the text after it starts a new block that cannot merge
/// back into it; committed blocks keep their ids and instances and are never
/// parsed again. While the stream is open, a trailing line that may still
/// become block structure (a fence, list marker, heading marker or table
/// header waiting for its delimiter row) is held back until it is complete,
/// so output does not flash between kinds.
///
/// [close] parses the full text once, so the final document has the same
/// blocks as [MarkdownAdapter.parse], even for constructs that reach across
/// blocks, such as link reference definitions and footnotes.
final class MarkdownStream {
  /// Creates an empty stream that parses with [adapter].
  MarkdownStream({this.adapter = const MarkdownAdapter()});

  /// The adapter that parses the text.
  final MarkdownAdapter adapter;

  final StreamController<MarkdownStreamUpdate> _updates =
      StreamController.broadcast(sync: true);

  final StringBuffer _committedText = StringBuffer();
  String _tail = '';
  List<Block> _committedBlocks = const [];
  int _committedMarkdownBlocks = 0;
  int _committedBudget = 0;
  TagflowDocument _document = TagflowDocument.empty();
  bool _closed = false;
  bool _disposed = false;

  /// The current document.
  TagflowDocument get document => _document;

  /// All text added so far.
  String get text => '$_committedText$_tail';

  /// Whether [close] was called.
  bool get isClosed => _closed;

  /// One event per change of [document]. The stream is done after the final
  /// update from [close], or after [dispose].
  Stream<MarkdownStreamUpdate> get updates => _updates.stream;

  /// Appends [chunk] and updates [document].
  ///
  /// Throws a [StateError] after [close] or [dispose].
  void add(String chunk) {
    if (_closed || _disposed) {
      throw StateError('Cannot add Markdown to a closed stream.');
    }
    if (chunk.isEmpty) return;
    _tail += chunk;
    _update();
  }

  /// Adds every chunk of [chunks], then calls [close] when [closeOnDone] is
  /// true.
  ///
  /// The returned future completes when [chunks] is done, and with an error
  /// when [chunks] reports one.
  Future<void> addStream(
    Stream<String> chunks, {
    bool closeOnDone = true,
  }) async {
    await for (final chunk in chunks) {
      if (_disposed) return;
      add(chunk);
    }
    if (closeOnDone && !_disposed) close();
  }

  /// Marks the text as complete and publishes the final document.
  ///
  /// Calling [close] more than once has no effect.
  void close() {
    if (_closed) return;
    _closed = true;
    _publish(adapter.parse(text).blocks, force: true);
    unawaited(_updates.close());
  }

  /// Stops publishing updates and ends [updates]. The stream takes no more
  /// text afterwards.
  void dispose() {
    _disposed = true;
    unawaited(_updates.close());
  }

  void _update() {
    final visible = _stableText(_tail);
    final groups = _parse(visible, _committedMarkdownBlocks, _committedBudget);
    final blocks = groups.flattened.toList();

    var newlyCommitted = 0;
    for (final split in _splitPoints(visible).take(_maxCommitAttempts)) {
      final head = _parse(
        visible.substring(0, split),
        _committedMarkdownBlocks,
        _committedBudget,
      );
      if (head.isEmpty) continue;
      final headBlocks = head.flattened.toList();
      final rest = _parse(
        visible.substring(split),
        _committedMarkdownBlocks + head.length,
        _committedBudget + _countBlocks(headBlocks),
      );
      final whole = [...headBlocks, ...rest.flattened];
      if (!const ListEquality<Block>().equals(whole, blocks)) continue;

      _committedText.write(_tail.substring(0, split));
      _tail = _tail.substring(split);
      _committedMarkdownBlocks += head.length;
      _committedBudget += _countBlocks(headBlocks);
      newlyCommitted = headBlocks.length;
      break;
    }

    final committedCount = _committedBlocks.length;
    _publish([..._committedBlocks, ...blocks]);
    if (newlyCommitted > 0) {
      _committedBlocks = List.unmodifiable(
        _document.blocks.take(committedCount + newlyCommitted),
      );
    }
  }

  List<List<Block>> _parse(String markdown, int firstIndex, int usedBlocks) =>
      parseMarkdownBlocks(
        adapter,
        markdown,
        firstIndex: firstIndex,
        usedBlocks: usedBlocks,
      );

  void _publish(List<Block> next, {bool force = false}) {
    final patch = DocumentPatch(
      baseRevision: _document.revision,
      ops: _diff(_document.blocks, next),
    );
    if (patch.ops.isEmpty && !force) return;

    final result = _document.apply(patch);
    if (!result.isAccepted) {
      // The diff only names ids it just read from the current document.
      throw StateError('Markdown stream produced a rejected patch: $result');
    }
    _document = result.value!;
    if (_disposed) return;
    _updates.add(
      MarkdownStreamUpdate(
        document: _document,
        patch: patch,
        isClosed: _closed,
      ),
    );
  }
}

/// The ops that turn the top-level [previous] blocks into [next]. Streaming
/// never reorders blocks, so removes, in-place replaces and inserts after
/// the preceding block are enough.
List<BlockOp> _diff(List<Block> previous, List<Block> next) {
  final before = {for (final block in previous) block.id: block};
  final nextIds = {for (final block in next) block.id};
  final ops = <BlockOp>[
    for (final block in previous)
      if (!nextIds.contains(block.id)) BlockOp.remove(block.id),
  ];
  String? preceding;
  for (final block in next) {
    final old = before[block.id];
    if (old == null) {
      ops.add(
        BlockOp.insert([
          block,
        ], at: preceding == null ? Place.start() : Place.after(preceding)),
      );
    } else if (old != block) {
      ops.add(BlockOp.replace(block.id, block));
    }
    preceding = block.id;
  }
  return ops;
}

int _countBlocks(Iterable<Block> blocks) =>
    blocks.fold(0, (count, block) => count + 1 + _countBlocks(block.children));

/// The part of an open stream's [text] that is safe to show now.
///
/// Holds back a trailing line that may still become block structure, and a
/// table header row whose delimiter row has not arrived yet.
String _stableText(String text) {
  final lastNewline = text.lastIndexOf('\n');
  final complete = text.substring(0, lastNewline + 1);
  final partial = text.substring(lastNewline + 1);
  final lines = complete.split('\n')..removeLast();
  final inFence = _endsInsideFence(lines);

  if (partial.isEmpty) {
    // Fall through to the table header check below.
  } else if (inFence) {
    return _fenceCharsOnly.hasMatch(partial) ? complete : text;
  } else if (!_isUnstableLine(partial, lines.lastOrNull)) {
    return text;
  }
  if (inFence || lines.isEmpty) return complete;

  // A pipe row that starts a block is a potential table header. Until the
  // delimiter row is complete it would show as a paragraph.
  final last = lines.last;
  final beforeLast = lines.length > 1 ? lines[lines.length - 2] : null;
  if (_pipeRow.hasMatch(last) &&
      (beforeLast == null || !_pipeRow.hasMatch(beforeLast))) {
    return complete.substring(0, complete.length - last.length - 1);
  }
  return complete;
}

bool _isUnstableLine(String partial, String? previousLine) {
  if (_pipeRow.hasMatch(partial)) {
    // A partial body row shows fine. A potential header or delimiter row
    // does not.
    final previousIsRow =
        previousLine != null && _pipeRow.hasMatch(previousLine);
    return !previousIsRow || _delimiterRow.hasMatch(partial);
  }
  return _structuralPrefix.hasMatch(partial);
}

bool _endsInsideFence(List<String> lines) {
  String? fence;
  for (final line in lines) {
    fence = _nextFence(fence, line);
  }
  return fence != null;
}

/// Tracks fenced code blocks line by line: returns the open fence marker
/// after [line], or null outside a fence.
String? _nextFence(String? fence, String line) {
  if (fence == null) return _fenceOpen.firstMatch(line)?.group(1);
  final trimmed = line.trim();
  final closes =
      trimmed.length >= fence.length &&
      trimmed.split('').every((char) => char == fence[0]);
  return closes ? null : fence;
}

/// Offsets in [text] where a committed block may end, latest first.
///
/// A candidate is the start of a complete, non-blank line that follows a
/// blank line outside a fenced code block. Callers still check that
/// splitting there parses the same as the whole text.
List<int> _splitPoints(String text) {
  final candidates = <int>[];
  String? fence;
  var offset = 0;
  var previousBlank = false;
  while (true) {
    final end = text.indexOf('\n', offset);
    // Only complete lines count, so a block start is never judged on half a
    // line.
    if (end < 0) break;
    final line = text.substring(offset, end);
    final blank = fence == null && _blankLine.hasMatch(line);
    if (fence == null && !blank && previousBlank && offset > 0) {
      candidates.add(offset);
    }
    fence = _nextFence(fence, line);
    previousBlank = blank;
    offset = end + 1;
  }
  return candidates.reversed.toList(growable: false);
}
