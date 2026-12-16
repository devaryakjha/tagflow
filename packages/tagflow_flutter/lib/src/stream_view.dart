import 'package:flutter/widgets.dart';
import 'package:tagflow/tagflow.dart' show DocumentUpdate, TagflowDocument;
import 'package:tagflow_flutter/src/registry.dart';
import 'package:tagflow_flutter/src/theme.dart';
import 'package:tagflow_flutter/src/view.dart';

/// Renders a document that changes over time, such as an AI answer from a
/// `MarkdownStream`, from its stream of [updates].
///
/// ```dart
/// final answer = MarkdownStream();
/// // ...
/// TagflowStreamView(updates: answer.updates, initial: answer.document)
/// ```
///
/// Each update rebuilds the view with the new document. Blocks keep their
/// ids across updates, so only changed blocks rebuild and finished blocks
/// keep their state. The view does not own [updates]; whoever created the
/// producer closes it.
class TagflowStreamView extends StatelessWidget {
  /// Creates a view that shows [initial] until the first of [updates].
  const TagflowStreamView({
    required this.updates,
    this.initial,
    this.registry = const TagflowRegistry(),
    this.theme,
    this.onLink,
    this.selectable = false,
    super.key,
  });

  /// The updates to render.
  final Stream<DocumentUpdate> updates;

  /// The document to show before the first update. Empty when null.
  final TagflowDocument? initial;

  /// See [TagflowView.registry].
  final TagflowRegistry registry;

  /// See [TagflowView.theme].
  final TagflowTheme? theme;

  /// See [TagflowView.onLink].
  final ValueChanged<Uri>? onLink;

  /// See [TagflowView.selectable].
  final bool selectable;

  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentUpdate>(
    stream: updates,
    builder: (context, snapshot) => TagflowView(
      document: snapshot.data?.document ?? initial ?? TagflowDocument.empty(),
      registry: registry,
      theme: theme,
      onLink: onLink,
      selectable: selectable,
    ),
  );
}
