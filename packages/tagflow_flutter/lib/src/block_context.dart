import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:tagflow/tagflow.dart' show Block, ListItem, Mark, Span;
import 'package:tagflow_flutter/src/builtins.dart';
import 'package:tagflow_flutter/src/registry.dart';
import 'package:tagflow_flutter/src/theme.dart';

/// What a [TagflowBlockBuilder] gets to render one block.
///
/// Render nested blocks with [render] and [renderAll] so they go back
/// through the [registry], and turn spans into text with [spans] or [text]
/// so marks, links, the theme and the text scale apply the same way
/// everywhere.
final class TagflowBlockContext {
  TagflowBlockContext._(
    this.buildContext,
    this._scope,
    this.parent,
    this._pool,
  );

  /// The build context of the widget hosting this block.
  final BuildContext buildContext;

  /// The block that rendered this one, or null at the top level.
  final Block? parent;

  final ViewScope _scope;
  final _RecognizerPool _pool;

  /// The registry this view renders with.
  TagflowRegistry get registry => _scope.registry;

  /// The theme this view renders with.
  TagflowTheme get theme => _scope.theme;

  /// Called with the target of a link the reader activates, or null when
  /// links are not interactive.
  ValueChanged<Uri>? get onLink => _scope.onLink;

  /// Called with a task item whose checkbox the reader taps, or null when
  /// tasks are read-only.
  ValueChanged<ListItem>? get onTask => _scope.onTask;

  /// Renders [block] through the registry, keyed by its id so it keeps its
  /// state while it stays in the document.
  Widget render(Block block) => BlockHost(
    key: ValueKey(block.id),
    block: block,
    parent: _self,
    scope: _scope,
  );

  /// Renders [blocks] in a column, separated by the theme's block spacing.
  Widget renderAll(List<Block> blocks) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: theme.blockSpacing,
    children: [for (final block in blocks) render(block)],
  );

  /// Renders [block] with its built-in renderer, skipping app overrides and
  /// extensions. Useful for an override that decorates the default.
  Widget builtIn(Block block) => buildBuiltIn(this, block);

  /// Builds an [InlineSpan] from [spans] on top of [style], which defaults
  /// to the theme's paragraph style.
  ///
  /// Marks and links are styled from the theme, links call [onLink], and
  /// font sizes are already scaled by the ambient text scale, so show the
  /// result with [TextScaler.noScaling] (as [text] does). Call it while
  /// building, not from a later callback, so the link recognizers it creates
  /// are owned and disposed by this block.
  InlineSpan spans(List<Span> spans, {TextStyle? style}) {
    final base = style ?? theme.paragraphStyle;
    final scaler = MediaQuery.textScalerOf(buildContext);
    final onLink = this.onLink;
    TextStyle scaled(TextStyle s) =>
        s.copyWith(fontSize: scaler.scale(s.fontSize ?? 14));
    return TextSpan(
      style: scaled(base),
      children: [
        for (final span in spans)
          TextSpan(
            text: span.text,
            style: scaled(_styleFor(span, base)),
            recognizer: span.link == null || onLink == null
                ? null
                : (_pool.next()..onTap = () => onLink(span.link!)),
            mouseCursor: span.link == null || onLink == null
                ? null
                : SystemMouseCursors.click,
          ),
      ],
    );
  }

  /// Shows [spans] as one block of text. See [spans].
  Widget text(List<Span> spans, {TextStyle? style, TextAlign? textAlign}) =>
      Text.rich(
        this.spans(spans, style: style),
        textAlign: textAlign,
        textScaler: TextScaler.noScaling,
      );

  TextStyle _styleFor(Span span, TextStyle base) {
    var style = base;
    final decorations = <TextDecoration>[?base.decoration];
    for (final mark in span.marks) {
      switch (mark) {
        case Mark.strong:
          style = style.copyWith(fontWeight: FontWeight.bold);
        case Mark.emphasis:
          style = style.copyWith(fontStyle: FontStyle.italic);
        case Mark.underline:
          decorations.add(TextDecoration.underline);
        case Mark.strikethrough:
          decorations.add(TextDecoration.lineThrough);
        case Mark.code:
          style = style.merge(theme.inlineCodeStyle);
        case Mark.superscript:
          style = style.copyWith(
            fontSize: (style.fontSize ?? 14) * 0.75,
            fontFeatures: const [FontFeature.superscripts()],
          );
        case Mark.subscript:
          style = style.copyWith(
            fontSize: (style.fontSize ?? 14) * 0.75,
            fontFeatures: const [FontFeature.subscripts()],
          );
      }
    }
    if (span.link != null) {
      style = style.merge(theme.linkStyle);
      if (theme.linkStyle.decoration != null) {
        decorations.add(theme.linkStyle.decoration!);
      }
    }
    if (decorations.isNotEmpty) {
      style = style.copyWith(decoration: TextDecoration.combine(decorations));
    }
    return style;
  }

  // The block being built, so nested renders know their parent. Set by the
  // host before the builder runs.
  Block? _self;
}

/// The settings shared by every block of one view.
@immutable
final class ViewScope {
  /// Creates a scope.
  const ViewScope({
    required this.registry,
    required this.theme,
    required this.onLink,
    this.onTask,
  });

  /// The registry blocks render through.
  final TagflowRegistry registry;

  /// The resolved theme.
  final TagflowTheme theme;

  /// The link callback.
  final ValueChanged<Uri>? onLink;

  /// The task callback.
  final ValueChanged<ListItem>? onTask;
}

/// Creates the context the top-level blocks of a view render from.
TagflowBlockContext rootContext(BuildContext context, ViewScope scope) =>
    TagflowBlockContext._(context, scope, null, _RecognizerPool());

/// Hosts one block: owns its link recognizers and builds it through the
/// registry.
class BlockHost extends StatefulWidget {
  /// Creates a host for [block].
  const BlockHost({
    required this.block,
    required this.parent,
    required this.scope,
    super.key,
  });

  /// The block to build.
  final Block block;

  /// The block that rendered this one.
  final Block? parent;

  /// The view settings.
  final ViewScope scope;

  @override
  State<BlockHost> createState() => _BlockHostState();
}

class _BlockHostState extends State<BlockHost> {
  final _pool = _RecognizerPool();

  @override
  void dispose() {
    _pool.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _pool.reset();
    final blockContext = TagflowBlockContext._(
      context,
      widget.scope,
      widget.parent,
      _pool,
    ).._self = widget.block;
    return widget.scope.registry.build(blockContext, widget.block);
  }
}

final class _RecognizerPool {
  final _recognizers = <TapGestureRecognizer>[];
  var _used = 0;

  void reset() => _used = 0;

  TapGestureRecognizer next() {
    if (_used == _recognizers.length) {
      _recognizers.add(TapGestureRecognizer());
    }
    return _recognizers[_used++];
  }

  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }
}
