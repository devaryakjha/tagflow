import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:kata/kata.dart';
import 'package:tagflow/tagflow.dart';
import 'package:tagflow_flutter/tagflow_flutter.dart';
import 'package:tagflow_kata/src/reader.dart';

/// Shows a [DocumentReader]'s document and drives its cursor from the
/// keyboard.
///
/// While focused, the up and down arrows move between blocks, left and
/// right between a block's text and its targets, and Enter or Space
/// activates the target. The active block gets an outline and scrolls into
/// view, and each move is announced to screen readers. Disclosures follow
/// the reader in both directions, so a tap on a summary also opens it for
/// the cursor.
///
/// Everything the reader cannot do itself goes to [onAction]: opening a
/// link, copying code and changing the document, from the keyboard, a tap
/// or a screen reader alike. A tap on a task item, or a screen reader's
/// activate on its checkbox, sends the same [ChangeDocument] as Enter. Apply a
/// [ChangeDocument] patch, then pass the new document to
/// [DocumentReader.update]; the view rebuilds from the reader.
class TagflowReaderView extends StatefulWidget {
  /// Creates a view of [reader].
  const TagflowReaderView({
    required this.reader,
    this.onAction,
    this.registry = const TagflowRegistry(),
    this.theme,
    this.focusNode,
    this.autofocus = false,
    super.key,
  });

  /// The reader to show and drive. The caller owns and disposes it.
  final DocumentReader reader;

  /// Called with each action the host should carry out.
  final ValueChanged<TagflowAction>? onAction;

  /// The registry to render with. Disclosures are rendered by the view so
  /// they stay in step with the reader.
  final TagflowRegistry registry;

  /// The theme, or null for the ambient one, as [TagflowView.theme].
  final TagflowTheme? theme;

  /// The focus node for keyboard input, or null for an internal one.
  final FocusNode? focusNode;

  /// Whether to take focus when first built.
  final bool autofocus;

  @override
  State<TagflowReaderView> createState() => _TagflowReaderViewState();
}

class _TagflowReaderViewState extends State<TagflowReaderView> {
  StreamSubscription<Object?>? _transitions;
  bool _focused = false;

  DocumentReader get _reader => widget.reader;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(TagflowReaderView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reader != widget.reader) {
      unawaited(_transitions?.cancel());
      _listen();
    }
  }

  @override
  void dispose() {
    unawaited(_transitions?.cancel());
    super.dispose();
  }

  void _listen() {
    _transitions = _reader.cursor.transitions.listen((transition) {
      if (transition.before == transition.after) return;
      if (mounted) setState(() {});
      if (transition.origin == Origin.keyboard) _announce();
    });
  }

  void _announce() {
    final label = _reader.activeTarget?.label;
    if (label == null) return;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        label,
        Directionality.of(context),
      ),
    );
  }

  void _act(TagflowAction? action) {
    if (action != null) widget.onAction?.call(action);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final intent = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => const MoveGroup(by: 1),
      LogicalKeyboardKey.arrowUp => const MoveGroup(by: -1),
      LogicalKeyboardKey.arrowRight => const MoveActive(by: 1),
      LogicalKeyboardKey.arrowLeft => const MoveActive(by: -1),
      _ => null,
    };
    if (intent != null) {
      _reader.cursor.apply(intent, origin: Origin.keyboard);
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.space)) {
      _act(_reader.activate());
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final active = _focused ? _reader.activeUnit?.id : null;
    final inner = widget.registry.override<DisclosureBlock>(
      (context, block) => TagflowDisclosure(
        summary: context.text(block.summary),
        expanded: _reader.expanded.contains(block.id),
        onExpandedChanged: (open) {
          _reader.setExpanded(block.id, expanded: open);
          _act(ToggleDisclosure(blockId: block.id, expanded: open));
        },
        child: context.renderAll(block.children),
      ),
    );
    final registry = const TagflowRegistry()
        .override<Block>(
          (context, block) => _Stop(
            active: block.id == active,
            color: context.theme.linkStyle.color ?? const Color(0xFF0969DA),
            child: inner.build(context, block),
          ),
        )
        .withFallback(inner.buildFallback);
    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onKeyEvent: _onKey,
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: TagflowView(
        document: _reader.document,
        registry: registry,
        theme: widget.theme,
        onLink: (url) => _act(OpenLink(url)),
        onTask: (item) => _act(_reader.toggleTask(item.id)),
      ),
    );
  }
}

/// Outlines the active block and scrolls it into view.
class _Stop extends StatefulWidget {
  const _Stop({required this.active, required this.color, required this.child});

  final bool active;
  final Color color;
  final Widget child;

  @override
  State<_Stop> createState() => _StopState();
}

class _StopState extends State<_Stop> {
  @override
  void didUpdateWidget(_Stop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(Scrollable.ensureVisible(context));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border.all(color: widget.color, width: 2),
        borderRadius: const BorderRadius.all(Radius.circular(4)),
      ),
      child: widget.child,
    );
  }
}
