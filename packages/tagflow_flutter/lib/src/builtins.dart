import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' hide TableCell;
import 'package:tagflow/tagflow.dart';
import 'package:tagflow_flutter/src/block_context.dart';

/// Builds the built-in widget for [block].
///
/// The switch is exhaustive over the sealed [Block] type, so a new block
/// type fails to compile until it renders here.
Widget buildBuiltIn(TagflowBlockContext context, Block block) {
  final theme = context.theme;
  return switch (block) {
    ParagraphBlock(:final spans) => context.text(spans),
    HeadingBlock(:final level, :final spans) => Semantics(
      header: true,
      headingLevel: level,
      child: context.text(spans, style: theme.headingStyle(level)),
    ),
    ListBlock() => _list(context, block),
    ListItem() => _listItem(context, block),
    QuoteBlock(:final children) => Container(
      padding: const EdgeInsetsDirectional.only(start: 12),
      decoration: BoxDecoration(
        border: BorderDirectional(start: theme.quoteBorder),
      ),
      child: context.renderAll(children),
    ),
    CalloutBlock() => _callout(context, block),
    DisclosureBlock(
      :final summary,
      :final children,
      :final initiallyExpanded,
    ) =>
      TagflowDisclosure(
        summary: context.text(summary),
        initiallyExpanded: initiallyExpanded,
        child: context.renderAll(children),
      ),
    CodeBlock(:final text) => _code(context, text),
    ImageBlock() => _image(context, block),
    DividerBlock() => ExcludeSemantics(
      child: Container(
        height: 1,
        margin: const EdgeInsets.symmetric(vertical: 8),
        color: theme.dividerColor,
      ),
    ),
    TableBlock() => _table(context, block),
    EmbedBlock() => context.registry.buildFallback(context, block),
  };
}

/// The fallback used when a registry sets none: a muted label for an
/// [EmbedBlock.unsupported] placeholder, nothing for anything else.
Widget defaultFallback(TagflowBlockContext context, Block block) {
  if (block is EmbedBlock && block.type == EmbedBlock.unsupported) {
    return Text(
      'Unsupported content',
      style: context.theme.mutedStyle.copyWith(
        fontSize: MediaQuery.textScalerOf(context.buildContext)
            .scale(context.theme.mutedStyle.fontSize ?? 12),
      ),
      textScaler: TextScaler.noScaling,
    );
  }
  return const SizedBox.shrink();
}

Widget _list(TagflowBlockContext context, ListBlock list) => Semantics(
  container: true,
  role: SemanticsRole.list,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: context.theme.blockSpacing / 3,
    children: [for (final item in list.items) context.render(item)],
  ),
);

Widget _listItem(TagflowBlockContext context, ListItem item) {
  final theme = context.theme;
  final list = context.parent;
  final items = list is ListBlock ? list.items : [item];
  final index = items.indexWhere((other) => identical(other, item));
  final position = index < 0 ? 0 : index;
  final ordered = list is ListBlock && list.ordered;
  final start = list is ListBlock ? list.start : 1;
  final checked = item.checked;

  final style = theme.paragraphStyle;
  final marker = checked == null
      ? Text.rich(
          context.spans([Span(ordered ? '${start + position}.' : '•')]),
          softWrap: false,
          textScaler: TextScaler.noScaling,
        )
      : _Checkbox(
          checked: checked,
          color: theme.linkStyle.color ?? style.color ?? theme.dividerColor,
          size: MediaQuery.textScalerOf(context.buildContext)
              .scale(style.fontSize ?? 16),
        );

  final onTask = context.onTask;
  final toggle = checked == null || onTask == null ? null : () => onTask(item);
  final semantic = Semantics(
    label: 'Item ${position + 1} of ${items.length}',
    checked: checked,
    onTap: toggle,
    excludeSemantics: true,
    child: marker,
  );
  final row = Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // The marker takes at least the indent and grows for long numbers.
      ConstrainedBox(
        constraints: BoxConstraints(minWidth: theme.listIndent),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(end: 6),
          child: semantic,
        ),
      ),
      Expanded(child: context.renderAll(item.children)),
    ],
  );
  return Semantics(
    container: true,
    role: SemanticsRole.listItem,
    // A tap anywhere on a task item toggles it, which gives touch a large
    // target; links inside it still win their own taps.
    child: toggle == null
        ? row
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: toggle,
            excludeFromSemantics: true,
            child: MouseRegion(cursor: SystemMouseCursors.click, child: row),
          ),
  );
}

Widget _callout(TagflowBlockContext context, CalloutBlock callout) {
  final color = context.theme.calloutColor(callout.tone);
  final name = callout.tone.name;
  final title = callout.title.isEmpty
      ? [Span(name[0].toUpperCase() + name.substring(1))]
      : callout.title;
  return Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      border: BorderDirectional(start: BorderSide(color: color, width: 4)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.theme.blockSpacing / 2,
      children: [
        context.text(
          title,
          style: context.theme.paragraphStyle.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
        context.renderAll(callout.children),
      ],
    ),
  );
}

Widget _code(TagflowBlockContext context, String text) {
  final theme = context.theme;
  final style = theme.codeBlockStyle;
  final scaler = MediaQuery.textScalerOf(context.buildContext);
  return DecoratedBox(
    decoration: BoxDecoration(
      color: theme.codeBlockBackground,
      borderRadius: BorderRadius.circular(6),
    ),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(12),
      child: Text(
        text,
        softWrap: false,
        textScaler: TextScaler.noScaling,
        style: style.copyWith(fontSize: scaler.scale(style.fontSize ?? 14)),
      ),
    ),
  );
}

Widget _image(TagflowBlockContext context, ImageBlock image) {
  final alt = image.alt;
  // Until the image loads, and if it fails, the alt text stands in for it,
  // so the image has a size and screen readers still find it.
  Widget placeholder() => alt.isEmpty
      ? SizedBox(width: image.width, height: image.height)
      : ExcludeSemantics(child: Text(alt, style: context.theme.mutedStyle));
  // The label sits outside the image so it holds while the placeholder
  // shows; an empty alt marks the image decorative and hides it.
  return Align(
    alignment: AlignmentDirectional.centerStart,
    child: Semantics(
      container: alt.isNotEmpty,
      image: alt.isNotEmpty,
      label: alt.isEmpty ? null : alt,
      child: Image.network(
        image.url.toString(),
        width: image.width,
        height: image.height,
        excludeFromSemantics: true,
        frameBuilder: (_, child, frame, synchronous) =>
            frame == null && !synchronous ? placeholder() : child,
        errorBuilder: (_, _, _) => placeholder(),
      ),
    ),
  );
}

Widget _table(TagflowBlockContext context, TableBlock table) {
  final theme = context.theme;
  final background = theme.codeBlockBackground;
  return Table(
    border: TableBorder.all(
      color: theme.tableBorder.color,
      width: theme.tableBorder.width,
    ),
    children: [
      for (final (r, row) in table.rows.indexed)
        TableRow(
          decoration: r < table.headerRows
              ? BoxDecoration(color: background)
              : null,
          children: [
            for (final (c, cell) in row.indexed)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Align(
                  alignment: switch (table.columns[c]) {
                    ColumnAlignment.start => AlignmentDirectional.topStart,
                    ColumnAlignment.center => AlignmentDirectional.topCenter,
                    ColumnAlignment.end => AlignmentDirectional.topEnd,
                  },
                  child: context.renderAll(cell.children),
                ),
              ),
          ],
        ),
    ],
  );
}

class _Checkbox extends StatelessWidget {
  const _Checkbox({
    required this.checked,
    required this.color,
    required this.size,
  });

  final bool checked;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: size * 0.2),
    child: Align(
      alignment: AlignmentDirectional.topStart,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: checked ? color : null,
          border: Border.all(color: color, width: 2),
          borderRadius: BorderRadius.circular(3),
        ),
        child: checked
            ? const CustomPaint(painter: _CheckPainter(Color(0xFFFFFFFF)))
            : null,
      ),
    ),
  );
}

// Drawn rather than taken from a font, so it never depends on which glyphs
// the app's font has.
class _ChevronPainter extends CustomPainter {
  const _ChevronPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide / 24;
    final path = Path()
      ..moveTo(10 * unit, 7 * unit)
      ..lineTo(15 * unit, 12 * unit)
      ..lineTo(10 * unit, 17 * unit);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * unit
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ChevronPainter oldDelegate) => oldDelegate.color != color;
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.2, size.height * 0.5)
      ..lineTo(size.width * 0.42, size.height * 0.72)
      ..lineTo(size.width * 0.8, size.height * 0.28);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.14,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) => oldDelegate.color != color;
}

/// The built-in disclosure: a summary row with a chevron that shows or
/// hides [child].
///
/// It keeps its own open state, starting from [initiallyExpanded], unless
/// [expanded] is given; then the owner controls it and gets each toggle
/// through [onExpandedChanged]. Overrides use the controlled form to drive
/// disclosures from outside, for example from a reading cursor.
class TagflowDisclosure extends StatefulWidget {
  /// Creates a disclosure.
  const TagflowDisclosure({
    required this.summary,
    required this.child,
    this.initiallyExpanded = false,
    this.expanded,
    this.onExpandedChanged,
    super.key,
  });

  /// The always visible row.
  final Widget summary;

  /// The content shown while open.
  final Widget child;

  /// Whether an uncontrolled disclosure starts open.
  final bool initiallyExpanded;

  /// Whether the disclosure is open, or null to let it keep its own state.
  final bool? expanded;

  /// Called with the new open state when the reader toggles it.
  final ValueChanged<bool>? onExpandedChanged;

  @override
  State<TagflowDisclosure> createState() => _DisclosureState();
}

class _DisclosureState extends State<TagflowDisclosure> {
  late bool _own = widget.initiallyExpanded;

  bool get _expanded => widget.expanded ?? _own;

  void _toggle() {
    final next = !_expanded;
    if (widget.expanded == null) setState(() => _own = next);
    widget.onExpandedChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final color = DefaultTextStyle.of(context).style.color;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) => _toggle(),
            ),
          },
          child: Semantics(
            button: true,
            expanded: _expanded,
            onTap: _toggle,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggle,
              excludeFromSemantics: true,
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: AnimatedRotation(
                      turns: _expanded ? 0.25 : 0,
                      duration: duration,
                      child: CustomPaint(
                        size: const Size.square(24),
                        painter: _ChevronPainter(
                          color ?? const Color(0xFF000000),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(child: widget.summary),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: duration,
          alignment: AlignmentDirectional.topStart,
          child: _expanded
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(start: 28, top: 4),
                  child: widget.child,
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}
