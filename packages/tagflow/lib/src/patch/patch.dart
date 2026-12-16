import 'package:kiso/kiso.dart';
import 'package:tagflow/src/model/blocks.dart';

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
