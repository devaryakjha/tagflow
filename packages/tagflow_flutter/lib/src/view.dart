import 'package:flutter/widgets.dart';
import 'package:tagflow/tagflow.dart' show ListItem, TagflowDocument;
import 'package:tagflow_flutter/src/block_context.dart';
import 'package:tagflow_flutter/src/registry.dart';
import 'package:tagflow_flutter/src/theme.dart';

/// Renders a [TagflowDocument] as native Flutter widgets.
///
/// Every block is built by [registry] and keyed by its id, so a block that
/// stays in the document keeps its state, such as whether a disclosure is
/// expanded, when [document] is replaced by an updated one.
///
/// Blocks render in a [Column] in document order, which is also the order
/// screen readers follow. Put the view in a scrollable to scroll it.
class TagflowView extends StatelessWidget {
  /// Creates a view of [document].
  const TagflowView({
    required this.document,
    this.registry = const TagflowRegistry(),
    this.theme,
    this.onLink,
    this.onTask,
    this.selectable = false,
    super.key,
  });

  /// The document to render.
  final TagflowDocument document;

  /// Decides which widget renders each block.
  final TagflowRegistry registry;

  /// The tokens to render with. Defaults to [TagflowTheme.of].
  final TagflowTheme? theme;

  /// Called with the target of a link the reader activates. Links are not
  /// interactive when this is null.
  final ValueChanged<Uri>? onLink;

  /// Called with a task item whose checkbox the reader taps or activates
  /// with a screen reader. Tasks are read-only when this is null. The view
  /// does not change the document: flip [ListItem.checked] and pass the
  /// new document back.
  final ValueChanged<ListItem>? onTask;

  /// Whether the reader can select and copy text across blocks.
  ///
  /// Selection uses a [SelectableRegion] with no toolbar of its own, so it
  /// needs no design system: keyboard copy works anywhere, and an app that
  /// wants a toolbar wraps the view in its own selection area instead.
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final scope = ViewScope(
      registry: registry,
      theme: theme ?? TagflowTheme.of(context),
      onLink: onLink,
      onTask: onTask,
    );
    final content = rootContext(context, scope).renderAll(document.blocks);
    return selectable
        ? SelectableRegion(
            selectionControls: emptyTextSelectionControls,
            child: content,
          )
        : content;
  }
}
