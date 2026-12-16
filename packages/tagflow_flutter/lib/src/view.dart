// See the note in theme.dart: Theme and SelectionArea still come from the
// deprecated material library on Flutter 3.50.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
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

  /// The tokens to render with. Defaults to the [TagflowTheme] in
  /// [ThemeData.extensions], or one derived from the ambient [ThemeData].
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
  /// Selection uses a [SelectionArea], which needs material localizations
  /// above it, as a [MaterialApp] provides.
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final scope = ViewScope(
      registry: registry,
      theme:
          theme ??
          themeData.extension<TagflowTheme>() ??
          TagflowTheme.fromTheme(themeData),
      onLink: onLink,
      onTask: onTask,
    );
    final content = rootContext(context, scope).renderAll(document.blocks);
    return selectable ? SelectionArea(child: content) : content;
  }
}
