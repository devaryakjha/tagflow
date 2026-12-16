import 'package:collection/collection.dart';
import 'package:kiso/kiso.dart';
import 'package:meta/meta.dart';
import 'package:tagflow/src/model/blocks.dart';
import 'package:tagflow/src/patch/patch.dart';

/// A rich content document: an ordered list of [blocks] at a [revision].
///
/// A document is an immutable value. It changes only through a patch, which
/// returns a new document with the next revision (see [apply]). Every block
/// id is unique within the document, so a patch, a widget key or an
/// interaction target can address any block by id.
@immutable
final class TagflowDocument {
  /// Creates a document of [blocks] at [revision].
  ///
  /// Throws an [ArgumentError] when two blocks share an id.
  TagflowDocument({required List<Block> blocks, int revision = 0})
    : this._(List.unmodifiable(blocks), revision);

  TagflowDocument._(this.blocks, this.revision)
    : _index = _indexBlocks(blocks) {
    RangeError.checkNotNegative(revision, 'revision');
  }

  /// An empty document at revision 0.
  factory TagflowDocument.empty() => TagflowDocument(blocks: const []);

  /// The top-level blocks, in reading order.
  final List<Block> blocks;

  /// The revision of this document. One accepted patch advances it by one.
  final int revision;

  final Map<String, _Entry> _index;

  /// Whether a block with [id] is anywhere in this document.
  bool contains(String id) => _index.containsKey(id);

  /// The block with [id], or null when there is none.
  Block? find(String id) => _index[id]?.block;

  /// The block that holds the block with [id], or null when that block is at
  /// the top level or not in this document.
  Block? parentOf(String id) => _index[id]?.parent;

  /// Every block in reading order, depth first.
  Iterable<Block> get allBlocks sync* {
    Iterable<Block> walk(List<Block> blocks) sync* {
      for (final block in blocks) {
        yield block;
        yield* walk(block.children);
      }
    }

    yield* walk(blocks);
  }

  /// Applies [patch], all or nothing.
  ///
  /// Returns the new document at the next revision when the patch changes
  /// something. The result is `stale` when [DocumentPatch.baseRevision] is
  /// not this [revision], `unknown` when an op names a missing id, and
  /// `invalid` when the result would break the document, such as a
  /// duplicate id or a paragraph directly inside a list. A rejected patch
  /// changes nothing.
  Result<TagflowDocument> apply(DocumentPatch patch) {
    if (patch.baseRevision != revision) {
      return Result.rejected(
        ResultCode.stale,
        'Patch is based on revision ${patch.baseRevision}, '
        'document is at $revision.',
      );
    }
    final result = blockTree.apply(blocks, patch.ops);
    return switch (result.code) {
      ResultCode.changed => Result.changed(
        TagflowDocument(blocks: result.value!, revision: patch.revision),
      ),
      ResultCode.unchanged => Result.unchanged(this),
      final code => Result.rejected(code, result.message),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is TagflowDocument &&
      other.revision == revision &&
      const ListEquality<Block>().equals(other.blocks, blocks);

  @override
  int get hashCode =>
      Object.hash(revision, const ListEquality<Block>().hash(blocks));
}

final class _Entry {
  const _Entry(this.block, this.parent);

  final Block block;
  final Block? parent;
}

Map<String, _Entry> _indexBlocks(List<Block> blocks) {
  final index = <String, _Entry>{};
  void visit(List<Block> blocks, Block? parent) {
    for (final block in blocks) {
      if (index.containsKey(block.id)) {
        throw ArgumentError.value(block.id, 'blocks', 'duplicate block id');
      }
      index[block.id] = _Entry(block, parent);
      visit(block.children, block);
    }
  }

  visit(blocks, null);
  return index;
}
