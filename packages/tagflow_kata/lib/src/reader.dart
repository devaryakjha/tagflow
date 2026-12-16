import 'package:kata/kata.dart';
import 'package:meta/meta.dart';
import 'package:tagflow/tagflow.dart';

/// Something the reading cursor can stop on inside a reading unit.
///
/// Each unit (a paragraph, a heading, a list item, a code block) starts with
/// a [ReadTarget] for its text, followed by the unit's interactive targets
/// in reading order.
@immutable
sealed class TagflowTarget {
  const TagflowTarget({required this.id, required this.label});

  /// The id of this target within its unit, such as `read` or `link.0`.
  final String id;

  /// What a screen reader says when the cursor lands here.
  final String label;
}

/// The text of a reading unit.
final class ReadTarget extends TagflowTarget {
  /// Creates the text stop of a unit.
  const ReadTarget({required super.label}) : super(id: 'read');
}

/// A link inside a unit's text.
final class LinkTarget extends TagflowTarget {
  /// Creates a stop for the [index]th link of a unit, pointing at [url].
  const LinkTarget({
    required int index,
    required this.url,
    required String text,
  }) : super(id: 'link.$index', label: 'Link, $text');

  /// Where the link goes.
  final Uri url;
}

/// The checkbox of a task list item.
final class TaskTarget extends TagflowTarget {
  /// Creates the checkbox stop of [item].
  TaskTarget(this.item)
    : super(
        id: 'task',
        label: item.checked! ? 'Checkbox, checked' : 'Checkbox, not checked',
      );

  /// The task item, whose [ListItem.checked] is not null.
  final ListItem item;
}

/// The toggle of a disclosure.
final class DisclosureTarget extends TagflowTarget {
  /// Creates the toggle stop of the disclosure [blockId].
  const DisclosureTarget({required this.blockId, required this.expanded})
    : super(id: 'toggle', label: expanded ? 'Collapse' : 'Expand');

  /// The disclosure's block id.
  final String blockId;

  /// Whether the disclosure is open.
  final bool expanded;
}

/// The copy button of a code block.
final class CopyTarget extends TagflowTarget {
  /// Creates the copy stop for [text].
  const CopyTarget(this.text) : super(id: 'copy', label: 'Copy code');

  /// The code to copy.
  final String text;
}

/// One stop of the block-by-block reading cursor: a block that reads as a
/// whole, and the targets inside it.
final class ReadingUnit {
  /// Creates a unit for the block [id].
  ReadingUnit({required this.id, required List<TagflowTarget> targets})
    : targets = List.unmodifiable(targets);

  /// The id of the block this unit reads.
  final String id;

  /// The unit's stops: its text first, then its targets in reading order.
  final List<TagflowTarget> targets;

  /// The text of this unit, as a screen reader says it.
  String get label => targets.first.label;
}

/// What the host should do when the reader activates a target. The reader
/// never performs side effects itself.
@immutable
sealed class TagflowAction {
  const TagflowAction();
}

/// Open [url], for example with `url_launcher`.
final class OpenLink extends TagflowAction {
  /// Creates the action.
  const OpenLink(this.url);

  /// The link target.
  final Uri url;
}

/// Put [text] on the clipboard.
final class CopyText extends TagflowAction {
  /// Creates the action.
  const CopyText(this.text);

  /// The text to copy.
  final String text;
}

/// Apply [patch] to the document, for example to check a task. The host
/// decides whether the change is allowed and calls [DocumentReader.update]
/// with the result.
final class ChangeDocument extends TagflowAction {
  /// Creates the action.
  const ChangeDocument(this.patch);

  /// The change, based on the reader's current document revision.
  final DocumentPatch patch;
}

/// A disclosure opened or closed. The reader already updated its units.
final class ToggleDisclosure extends TagflowAction {
  /// Creates the action.
  const ToggleDisclosure({required this.blockId, required this.expanded});

  /// The disclosure's block id.
  final String blockId;

  /// Whether it is open now.
  final bool expanded;
}

/// Reads a [TagflowDocument] block by block with a kata [GroupedCursor].
///
/// Each [ReadingUnit] is one kata group and each of its targets one choice,
/// so the cursor speaks kata's typed intents: `MoveGroup` moves between
/// blocks, `MoveActive` between a block's text and its links, task
/// checkbox, disclosure toggle or copy button, and `HighlightChoice` jumps to
/// one. Agents and tests drive it the same way people do.
///
/// ```dart
/// final reader = DocumentReader(document);
/// reader.cursor.apply(const MoveGroup(by: 1));
/// print(reader.activeTarget?.label);
/// switch (reader.activate()) {
///   case OpenLink(:final url): launchUrl(url);
///   case ChangeDocument(:final patch): save(patch);
///   case CopyText(:final text): copy(text);
///   case ToggleDisclosure() || null: break;
/// }
/// ```
///
/// Content inside a closed disclosure is not reachable until it opens.
/// Whoever creates the reader disposes it.
final class DocumentReader {
  /// Creates a reader of [document], with the disclosures in [expanded]
  /// open in addition to those the document opens initially.
  DocumentReader(TagflowDocument document, {Set<String> expanded = const {}})
    : _document = document,
      _expanded = {
        ...expanded,
        for (final block in document.allBlocks)
          if (block is DisclosureBlock && block.initiallyExpanded) block.id,
      } {
    _units = readingUnits(_document, expanded: _expanded);
    cursor = GroupedCursor(_units.map(_group));
  }

  /// The kata cursor. Apply intents to it to move; read its state for the
  /// active location.
  late final GroupedCursor cursor;

  TagflowDocument _document;
  final Set<String> _expanded;
  late List<ReadingUnit> _units;

  /// The document being read.
  TagflowDocument get document => _document;

  /// The reading units, in reading order.
  List<ReadingUnit> get units => _units;

  /// The ids of open disclosures.
  Set<String> get expanded => Set.unmodifiable(_expanded);

  /// The unit the cursor is on, or null in an empty document.
  ReadingUnit? get activeUnit {
    final id = cursor.state.active?.groupId;
    return id == null ? null : _units.firstWhere((unit) => unit.id == id);
  }

  /// The target the cursor is on, or null in an empty document.
  TagflowTarget? get activeTarget {
    final itemId = cursor.state.active?.itemId;
    return activeUnit?.targets.firstWhere((target) => target.id == itemId);
  }

  /// Replaces the document, keeping the cursor on the same block when it
  /// survives, or on its nearest surviving neighbor.
  void update(TagflowDocument document) {
    _document = document;
    _expanded.removeWhere((id) => document.find(id) is! DisclosureBlock);
    _refresh();
  }

  /// Opens or closes the disclosure [blockId].
  void setExpanded(String blockId, {required bool expanded}) {
    final changed = expanded
        ? _expanded.add(blockId)
        : _expanded.remove(blockId);
    if (changed) _refresh();
  }

  /// Activates the target under the cursor and returns what the host should
  /// do, or null when the cursor is on text.
  TagflowAction? activate() => switch (activeTarget) {
    LinkTarget(:final url) => OpenLink(url),
    CopyTarget(:final text) => CopyText(text),
    TaskTarget(:final item) => _task(item),
    DisclosureTarget(:final blockId, :final expanded) => _toggle(
      blockId,
      expanded: !expanded,
    ),
    ReadTarget() || null => null,
  };

  /// Moves the cursor to the task item [itemId] and returns the change that
  /// flips it, or null when [itemId] is not a task item in the document.
  /// Use it for a tap on the checkbox, so pointer and keyboard agree.
  ChangeDocument? toggleTask(String itemId) {
    final item = _document.find(itemId);
    if (item is! ListItem || item.checked == null) return null;
    if (_units.any((unit) => unit.id == itemId)) {
      cursor.apply(HighlightChoice(groupId: itemId, itemId: 'task'));
    }
    return _task(item);
  }

  ChangeDocument _task(ListItem item) => ChangeDocument(
    DocumentPatch(
      baseRevision: _document.revision,
      ops: [
        BlockOp.replace(
          item.id,
          ListItem(
            id: item.id,
            checked: !item.checked!,
            children: item.children,
          ),
        ),
      ],
    ),
  );

  ToggleDisclosure _toggle(String blockId, {required bool expanded}) {
    setExpanded(blockId, expanded: expanded);
    cursor.apply(HighlightChoice(groupId: blockId, itemId: 'toggle'));
    return ToggleDisclosure(blockId: blockId, expanded: expanded);
  }

  void _refresh() {
    _units = readingUnits(_document, expanded: _expanded);
    cursor.replaceGroups(_units.map(_group));
  }

  /// Disposes the cursor.
  void dispose() => cursor.dispose();
}

ChoiceGroup _group(ReadingUnit unit) => ChoiceGroup(
  id: unit.id,
  label: unit.label,
  items: [for (final target in unit.targets) Choice(target.id, target.label)],
);

/// The reading units of [document], in reading order.
///
/// Text blocks, list items, code, images with alt text, tables, callout
/// titles and disclosure summaries are units. Quotes, callouts and lists
/// are read through to their children. Dividers, decorative images and
/// embeds are skipped. Children of a disclosure count only when its id is
/// in [expanded].
List<ReadingUnit> readingUnits(
  TagflowDocument document, {
  Set<String> expanded = const {},
}) {
  final units = <ReadingUnit>[];

  void visit(List<Block> blocks) {
    for (final block in blocks) {
      switch (block) {
        case ParagraphBlock(:final id, :final spans):
          units.add(_textUnit(id, plainText(spans), spans));
        case HeadingBlock(:final id, :final level, :final spans):
          units.add(
            _textUnit(id, 'Heading level $level, ${plainText(spans)}', spans),
          );
        case ListBlock(:final items):
          for (final (index, item) in items.indexed) {
            final lead = item.children
                .takeWhile((child) => child is ParagraphBlock)
                .cast<ParagraphBlock>()
                .toList();
            final spans = [for (final p in lead) ...p.spans];
            final text = plainText(spans);
            units.add(
              ReadingUnit(
                id: item.id,
                targets: [
                  ReadTarget(
                    label: 'Item ${index + 1} of ${items.length}, $text',
                  ),
                  if (item.checked != null) TaskTarget(item),
                  ..._links(spans),
                ],
              ),
            );
            visit(item.children.skip(lead.length).toList());
          }
        case QuoteBlock(:final children):
          visit(children);
        case CalloutBlock(:final id, :final tone, :final title):
          final name = title.isEmpty ? _toneName(tone) : plainText(title);
          units.add(_textUnit(id, name, title));
          visit(block.children);
        case DisclosureBlock(:final id, :final summary):
          final open = expanded.contains(id);
          units.add(
            ReadingUnit(
              id: id,
              targets: [
                ReadTarget(label: plainText(summary)),
                DisclosureTarget(blockId: id, expanded: open),
                ..._links(summary),
              ],
            ),
          );
          if (open) visit(block.children);
        case CodeBlock(:final id, :final text, :final language):
          final lines = '\n'.allMatches(text.trimRight()).length + 1;
          units.add(
            ReadingUnit(
              id: id,
              targets: [
                ReadTarget(
                  label: [
                    'Code',
                    ?language,
                    '$lines ${lines == 1 ? 'line' : 'lines'}',
                  ].join(', '),
                ),
                CopyTarget(text),
              ],
            ),
          );
        case ImageBlock(:final id, :final alt) when alt.isNotEmpty:
          units.add(
            ReadingUnit(
              id: id,
              targets: [ReadTarget(label: 'Image, $alt')],
            ),
          );
        case TableBlock(:final id, :final rows, :final columns):
          units.add(
            ReadingUnit(
              id: id,
              targets: [
                ReadTarget(
                  label:
                      'Table, ${rows.length} rows, ${columns.length} columns',
                ),
                ..._links([
                  for (final child in block.children)
                    if (child is ParagraphBlock) ...child.spans,
                ]),
              ],
            ),
          );
        case ImageBlock() || DividerBlock() || EmbedBlock() || ListItem():
          break;
      }
    }
  }

  visit(document.blocks);
  return units;
}

ReadingUnit _textUnit(String id, String label, List<Span> spans) => ReadingUnit(
  id: id,
  targets: [
    ReadTarget(label: label),
    ..._links(spans),
  ],
);

/// One target per run of adjacent spans that share a link.
List<LinkTarget> _links(List<Span> spans) {
  final links = <LinkTarget>[];
  Uri? current;
  final text = StringBuffer();
  void flush() {
    if (current case final url?) {
      links.add(
        LinkTarget(index: links.length, url: url, text: text.toString()),
      );
    }
    text.clear();
  }

  for (final span in spans) {
    if (span.link != current) {
      flush();
      current = span.link;
    }
    if (current != null) text.write(span.text);
  }
  flush();
  return links;
}

String _toneName(CalloutTone tone) => switch (tone) {
  CalloutTone.note => 'Note',
  CalloutTone.tip => 'Tip',
  CalloutTone.important => 'Important',
  CalloutTone.warning => 'Warning',
  CalloutTone.caution => 'Caution',
};
