import 'package:kiso/kiso.dart';
import 'package:meta/meta.dart';
import 'package:tagflow/src/model/blocks.dart';
import 'package:tagflow/src/model/document.dart';

/// One tree operation on a document's blocks: `replace`, `insert`, `remove`
/// or `move`, addressed by block id. See kiso's [TreeOp].
typedef BlockOp = TreeOp<Block>;

/// An ordered list of [BlockOp]s based on one document revision. It applies
/// all or nothing; see `TagflowDocument.apply`.
///
/// ```dart
/// final patch = DocumentPatch(
///   baseRevision: document.revision,
///   ops: [
///     BlockOp.replace('intro', ParagraphBlock(id: 'intro', spans: [...])),
///     BlockOp.insert([DividerBlock(id: 'rule')], at: Place.after('intro')),
///     BlockOp.move('summary', to: Place.start()),
///   ],
/// );
/// ```
///
/// Span-level edits are a `replace` of the block that holds the spans.
typedef DocumentPatch = Patch<BlockOp>;

/// How tree patches see blocks: by id, through their children.
///
/// Only a [ContainerBlock] can take new children, and only children it
/// allows; anything else rejects the patch as invalid. Blocks inside table
/// cells can be found but not edited, so a table changes as one block.
final blockTree = TreeAccess<Block>(
  id: (block) => block.id,
  children: (block) => block.children,
  withChildren: (block, children) {
    if (block is! ContainerBlock) return null;
    try {
      return block.withChildren(children);
      // A container rejects children it can't hold with an ArgumentError;
      // for a patch that is an invalid request, not a programmer error.
      // ignore: avoid_catching_errors
    } on ArgumentError {
      return null;
    }
  },
);

/// The ops that turn the top-level [previous] blocks into [next], matching
/// blocks by id.
///
/// Blocks missing from [next] are removed, new ones inserted, blocks whose
/// content changed replaced, and blocks that changed place moved. Equal
/// blocks are left alone, so a renderer keeps their state. Any producer that
/// rebuilds a document, such as a model writing a reply, can stream its
/// changes this way:
///
/// ```dart
/// final patch = DocumentPatch(
///   baseRevision: current.revision,
///   ops: diffBlocks(current.blocks, rebuilt),
/// );
/// ```
///
/// Changes inside a block come out as one `replace` of that top-level block.
List<BlockOp> diffBlocks(List<Block> previous, List<Block> next) {
  final before = {for (final block in previous) block.id: block};
  final nextIds = {for (final block in next) block.id};
  final ops = <BlockOp>[
    for (final block in previous)
      if (!nextIds.contains(block.id)) BlockOp.remove(block.id),
  ];
  final order = [
    for (final block in previous)
      if (nextIds.contains(block.id)) block.id,
  ];
  for (var i = 0; i < next.length; i++) {
    final block = next[i];
    final place = i == 0 ? Place.start() : Place.after(next[i - 1].id);
    final old = before[block.id];
    if (old == null) {
      ops.add(BlockOp.insert([block], at: place));
      order.insert(i, block.id);
      continue;
    }
    if (order[i] != block.id) {
      ops.add(BlockOp.move(block.id, to: place));
      order
        ..remove(block.id)
        ..insert(i, block.id);
    }
    if (old != block) ops.add(BlockOp.replace(block.id, block));
  }
  return ops;
}

/// One change to a live document: the [document] after it and the [patch]
/// that produced it.
///
/// Producers such as `MarkdownStream` publish these. Apply [patch] to a
/// remote copy, or render [document] directly.
@immutable
final class DocumentUpdate {
  /// Creates an update.
  const DocumentUpdate({
    required this.document,
    required this.patch,
    this.isClosed = false,
  });

  /// The document after this update.
  final TagflowDocument document;

  /// The patch that turned the previous document into [document]. Blocks it
  /// does not touch are the same instances as before.
  ///
  /// A producer may publish an empty patch with its final update.
  final DocumentPatch patch;

  /// Whether this is the producer's last update.
  final bool isClosed;
}
