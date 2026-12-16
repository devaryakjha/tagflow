import 'package:collection/collection.dart';
import 'package:meta/meta.dart';
import 'package:tagflow/src/model/span.dart';

const _spans = ListEquality<Span>();
const _blocks = ListEquality<Block>();
const _json = DeepCollectionEquality();

List<T> _frozen<T>(List<T> values) => List.unmodifiable(values);

void _checkId(String id) {
  if (id.trim().isEmpty) {
    throw ArgumentError.value(id, 'id', 'must not be blank');
  }
}

/// A block of content with a stable [id].
///
/// The hierarchy is sealed, so a `switch` over a [Block] is exhaustive and a
/// renderer that misses a block type fails to compile. Content that is not
/// one of the built-in blocks arrives as an [EmbedBlock] with a namespaced
/// type id.
///
/// Ids are unique within a document and stable across edits, patches and
/// JSON round trips. Patches, widget keys and interaction targets address a
/// block by its id, never by its position.
@immutable
sealed class Block {
  Block(this.id) {
    _checkId(id);
  }

  /// The stable id of this block.
  final String id;

  /// The blocks nested directly inside this block, in order.
  ///
  /// Empty for blocks that hold only text or data.
  List<Block> get children => const [];
}

/// A block whose children can be replaced as a whole.
///
/// Tree patches use this to insert, append, move and remove blocks anywhere
/// in a document.
sealed class ContainerBlock extends Block {
  ContainerBlock(super.id);

  /// Returns a copy of this block with [children] in place of its own.
  ///
  /// Throws an [ArgumentError] when a child is not allowed here, such as a
  /// paragraph directly inside a [ListBlock].
  ContainerBlock withChildren(List<Block> children);
}

/// A paragraph of text.
final class ParagraphBlock extends Block {
  /// Creates a paragraph from [spans].
  ParagraphBlock({required String id, required List<Span> spans})
    : spans = _frozen(spans),
      super(id);

  /// The text of the paragraph.
  final List<Span> spans;

  @override
  bool operator ==(Object other) =>
      other is ParagraphBlock &&
      other.id == id &&
      _spans.equals(other.spans, spans);

  @override
  int get hashCode => Object.hash(id, _spans.hash(spans));
}

/// A section heading, from level 1 (most important) to 6.
final class HeadingBlock extends Block {
  /// Creates a heading of [level] from [spans].
  HeadingBlock({
    required String id,
    required this.level,
    required List<Span> spans,
  }) : spans = _frozen(spans),
       super(id) {
    RangeError.checkValueInInterval(level, 1, 6, 'level');
  }

  /// The heading level, from 1 to 6.
  final int level;

  /// The text of the heading.
  final List<Span> spans;

  @override
  bool operator ==(Object other) =>
      other is HeadingBlock &&
      other.id == id &&
      other.level == level &&
      _spans.equals(other.spans, spans);

  @override
  int get hashCode => Object.hash(id, level, _spans.hash(spans));
}

/// An ordered or unordered list of [ListItem]s.
final class ListBlock extends ContainerBlock {
  /// Creates a list of [items].
  ///
  /// An [ordered] list numbers its items from [start].
  ListBlock({
    required String id,
    required List<ListItem> items,
    this.ordered = false,
    this.start = 1,
  }) : items = _frozen(items),
       super(id);

  /// The items of the list, in order.
  final List<ListItem> items;

  /// Whether the items are numbered.
  final bool ordered;

  /// The number of the first item in an [ordered] list.
  final int start;

  @override
  List<Block> get children => items;

  @override
  ListBlock withChildren(List<Block> children) {
    final items = <ListItem>[];
    for (final child in children) {
      if (child is! ListItem) {
        throw ArgumentError.value(
          child.id,
          'children',
          'a list holds only list items',
        );
      }
      items.add(child);
    }
    return ListBlock(id: id, items: items, ordered: ordered, start: start);
  }

  @override
  bool operator ==(Object other) =>
      other is ListBlock &&
      other.id == id &&
      other.ordered == ordered &&
      other.start == start &&
      _blocks.equals(other.items, items);

  @override
  int get hashCode => Object.hash(id, ordered, start, _blocks.hash(items));
}

/// One item of a [ListBlock].
///
/// An item holds blocks, so it can contain several paragraphs or a nested
/// list. A task list item has a [checked] state; other items leave it null.
final class ListItem extends ContainerBlock {
  /// Creates a list item holding [children].
  ListItem({required String id, required List<Block> children, this.checked})
    : children = _frozen(children),
      super(id);

  @override
  final List<Block> children;

  /// Whether a task item is done, or null when this is not a task item.
  final bool? checked;

  @override
  ListItem withChildren(List<Block> children) =>
      ListItem(id: id, children: children, checked: checked);

  @override
  bool operator ==(Object other) =>
      other is ListItem &&
      other.id == id &&
      other.checked == checked &&
      _blocks.equals(other.children, children);

  @override
  int get hashCode => Object.hash(id, checked, _blocks.hash(children));
}

/// Quoted content, such as a Markdown or HTML blockquote.
final class QuoteBlock extends ContainerBlock {
  /// Creates a quote holding [children].
  QuoteBlock({required String id, required List<Block> children})
    : children = _frozen(children),
      super(id);

  @override
  final List<Block> children;

  @override
  QuoteBlock withChildren(List<Block> children) =>
      QuoteBlock(id: id, children: children);

  @override
  bool operator ==(Object other) =>
      other is QuoteBlock &&
      other.id == id &&
      _blocks.equals(other.children, children);

  @override
  int get hashCode => Object.hash(id, _blocks.hash(children));
}

/// The tone of a [CalloutBlock], which decides its color and icon.
enum CalloutTone {
  /// A note with no particular urgency.
  note,

  /// Helpful extra information.
  tip,

  /// Something the reader should not miss.
  important,

  /// A risk the reader should consider.
  warning,

  /// A risk of losing data or breaking something.
  caution,
}

/// Content set apart with a tone, such as a GitHub-style alert.
final class CalloutBlock extends ContainerBlock {
  /// Creates a callout of [tone] holding [children], with an optional
  /// [title].
  CalloutBlock({
    required String id,
    required this.tone,
    required List<Block> children,
    List<Span> title = const [],
  }) : children = _frozen(children),
       title = _frozen(title),
       super(id);

  /// The tone of the callout.
  final CalloutTone tone;

  /// The title of the callout. When empty, renderers show the tone's name.
  final List<Span> title;

  @override
  final List<Block> children;

  @override
  CalloutBlock withChildren(List<Block> children) =>
      CalloutBlock(id: id, tone: tone, title: title, children: children);

  @override
  bool operator ==(Object other) =>
      other is CalloutBlock &&
      other.id == id &&
      other.tone == tone &&
      _spans.equals(other.title, title) &&
      _blocks.equals(other.children, children);

  @override
  int get hashCode =>
      Object.hash(id, tone, _spans.hash(title), _blocks.hash(children));
}

/// Content hidden behind a summary until the reader expands it, such as an
/// HTML `details` element.
final class DisclosureBlock extends ContainerBlock {
  /// Creates a disclosure showing [summary] and hiding [children].
  DisclosureBlock({
    required String id,
    required List<Span> summary,
    required List<Block> children,
    this.initiallyExpanded = false,
  }) : summary = _frozen(summary),
       children = _frozen(children),
       super(id);

  /// The text that is always visible and toggles the content.
  final List<Span> summary;

  @override
  final List<Block> children;

  /// Whether the content starts expanded.
  final bool initiallyExpanded;

  @override
  DisclosureBlock withChildren(List<Block> children) => DisclosureBlock(
    id: id,
    summary: summary,
    children: children,
    initiallyExpanded: initiallyExpanded,
  );

  @override
  bool operator ==(Object other) =>
      other is DisclosureBlock &&
      other.id == id &&
      other.initiallyExpanded == initiallyExpanded &&
      _spans.equals(other.summary, summary) &&
      _blocks.equals(other.children, children);

  @override
  int get hashCode => Object.hash(
    id,
    initiallyExpanded,
    _spans.hash(summary),
    _blocks.hash(children),
  );
}

/// A block of preformatted code.
final class CodeBlock extends Block {
  /// Creates a code block of [text] in [language].
  CodeBlock({required String id, required this.text, this.language})
    : super(id);

  /// The code, with its line breaks.
  final String text;

  /// The language of the code, such as `dart`, or null when unknown.
  final String? language;

  @override
  bool operator ==(Object other) =>
      other is CodeBlock &&
      other.id == id &&
      other.text == text &&
      other.language == language;

  @override
  int get hashCode => Object.hash(id, text, language);
}

/// An image with a text alternative.
final class ImageBlock extends Block {
  /// Creates an image loaded from [url] and described by [alt].
  ///
  /// An empty [alt] marks the image as decorative, so screen readers skip it.
  ImageBlock({
    required String id,
    required this.url,
    this.alt = '',
    this.width,
    this.height,
  }) : super(id);

  /// Where the image loads from.
  final Uri url;

  /// The text alternative, read by screen readers and shown if the image
  /// fails to load.
  final String alt;

  /// The intended width in logical pixels, when known.
  final double? width;

  /// The intended height in logical pixels, when known.
  final double? height;

  @override
  bool operator ==(Object other) =>
      other is ImageBlock &&
      other.id == id &&
      other.url == url &&
      other.alt == alt &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(id, url, alt, width, height);
}

/// A thematic break between sections.
final class DividerBlock extends Block {
  /// Creates a divider.
  DividerBlock({required String id}) : super(id);

  @override
  bool operator ==(Object other) => other is DividerBlock && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// How the cells of a [TableBlock] column align their content.
enum ColumnAlignment {
  /// Aligned to the start of the reading direction.
  start,

  /// Centered.
  center,

  /// Aligned to the end of the reading direction.
  end,
}

/// One cell of a [TableBlock].
@immutable
final class TableCell {
  /// Creates a cell holding [children].
  TableCell({required List<Block> children}) : children = _frozen(children);

  /// Creates a cell holding one paragraph of [spans], the common case for
  /// Markdown tables.
  TableCell.text({required String id, required List<Span> spans})
    : children = List.unmodifiable([ParagraphBlock(id: id, spans: spans)]);

  /// The content of the cell.
  final List<Block> children;

  @override
  bool operator ==(Object other) =>
      other is TableCell && _blocks.equals(other.children, children);

  @override
  int get hashCode => _blocks.hash(children);
}

/// A table of rows and columns.
///
/// Rows and cells are plain values without ids, so a table changes as one
/// block. The first [headerRows] rows are column headers. Every row has one
/// cell per entry in [columns].
final class TableBlock extends Block {
  /// Creates a table of [rows] with the given [columns].
  TableBlock({
    required String id,
    required List<ColumnAlignment> columns,
    required List<List<TableCell>> rows,
    this.headerRows = 0,
  }) : columns = _frozen(columns),
       rows = _frozen([for (final row in rows) _frozen(row)]),
       super(id) {
    RangeError.checkValueInInterval(headerRows, 0, rows.length, 'headerRows');
    for (final row in rows) {
      if (row.length != columns.length) {
        throw ArgumentError.value(
          row.length,
          'rows',
          'every row needs ${columns.length} cells',
        );
      }
    }
  }

  /// The alignment of each column.
  final List<ColumnAlignment> columns;

  /// The rows of the table, header rows first.
  final List<List<TableCell>> rows;

  /// How many of the first [rows] are header rows.
  final int headerRows;

  @override
  List<Block> get children => [
    for (final row in rows)
      for (final cell in row) ...cell.children,
  ];

  @override
  bool operator ==(Object other) =>
      other is TableBlock &&
      other.id == id &&
      other.headerRows == headerRows &&
      const ListEquality<ColumnAlignment>().equals(other.columns, columns) &&
      const DeepCollectionEquality().equals(other.rows, rows);

  @override
  int get hashCode => Object.hash(
    id,
    headerRows,
    const ListEquality<ColumnAlignment>().hash(columns),
    const DeepCollectionEquality().hash(rows),
  );
}

/// Content that is not a built-in block: a namespaced [type] id with JSON
/// [attributes] and optional [children].
///
/// Charts, Canvas tiles and app-specific widgets arrive this way, for
/// example `canvas.github.repo@1`. A renderer that does not know [type]
/// shows its fallback and never guesses. Adapters also use the reserved type
/// [EmbedBlock.unsupported] for content a content policy chose to keep as a
/// placeholder.
final class EmbedBlock extends ContainerBlock {
  /// Creates an embed of [type].
  ///
  /// [type] must be namespaced with a dot, such as `acme.chart`, so it never
  /// collides with a built-in block. [attributes] must hold JSON values only.
  EmbedBlock({
    required String id,
    required this.type,
    Map<String, Object?> attributes = const {},
    List<Block> children = const [],
  }) : attributes = Map.unmodifiable(attributes),
       children = _frozen(children),
       super(id) {
    if (!type.contains('.') || type.trim() != type) {
      throw ArgumentError.value(
        type,
        'type',
        'must be namespaced, like acme.chart',
      );
    }
  }

  /// The type id of content a content policy kept as a placeholder. Its
  /// `source` attribute names what was dropped, such as `video`.
  static const unsupported = 'tagflow.unsupported';

  /// The namespaced type id, such as `canvas.github.repo@1`.
  final String type;

  /// The data for this embed, as JSON values.
  final Map<String, Object?> attributes;

  @override
  final List<Block> children;

  @override
  EmbedBlock withChildren(List<Block> children) => EmbedBlock(
    id: id,
    type: type,
    attributes: attributes,
    children: children,
  );

  @override
  bool operator ==(Object other) =>
      other is EmbedBlock &&
      other.id == id &&
      other.type == type &&
      _json.equals(other.attributes, attributes) &&
      _blocks.equals(other.children, children);

  @override
  int get hashCode =>
      Object.hash(id, type, _json.hash(attributes), _blocks.hash(children));
}
