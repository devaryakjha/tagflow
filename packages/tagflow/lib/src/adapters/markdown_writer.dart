import 'package:meta/meta.dart';
import 'package:tagflow/src/model/blocks.dart';
import 'package:tagflow/src/model/document.dart';
import 'package:tagflow/src/model/span.dart';

/// Writes a [TagflowDocument] as GitHub-flavored Markdown that
/// `MarkdownAdapter` reads back to the same blocks.
///
/// Use it to save a document that is stored as Markdown after a change,
/// such as a checked task. Everything `MarkdownAdapter` produces round
/// trips, ids included. A few things Markdown cannot say are written as
/// close as it gets:
///
/// - superscript, subscript and underline marks are dropped, keeping the
///   text;
/// - a callout's custom title is dropped (an alert has only its tone);
/// - a disclosure becomes its summary in bold followed by its content;
/// - an embed writes only its children;
/// - a table without a header row gets an empty one, and hard line breaks
///   in headings and table cells become spaces.
@immutable
final class MarkdownWriter {
  /// Creates a writer.
  const MarkdownWriter();

  /// The Markdown for [document], ending in a newline when not empty.
  String write(TagflowDocument document) => writeBlocks(document.blocks);

  /// The Markdown for [blocks], ending in a newline when not empty.
  String writeBlocks(List<Block> blocks) {
    final text = _blocks(blocks);
    return text.isEmpty ? '' : '$text\n';
  }
}

String _blocks(List<Block> blocks) =>
    [for (final block in blocks) _block(block)]
        .where((text) => text.isNotEmpty)
        .join('\n\n');

String _block(Block block) => switch (block) {
  ParagraphBlock(:final spans) => _inline(spans),
  HeadingBlock(:final level, :final spans) =>
    '${'#' * level} ${_inline(spans, breaks: false)}',
  ListBlock() => _list(block),
  ListItem() => _blocks(block.children),
  QuoteBlock(:final children) => _quote(_blocks(children)),
  CalloutBlock(:final tone, :final children) => _quote(
    [
      '[!${tone.name.toUpperCase()}]',
      _blocks(children),
    ].where((text) => text.isNotEmpty).join('\n'),
  ),
  DisclosureBlock(:final summary, :final children) => _blocks([
    ParagraphBlock(
      id: block.id,
      spans: [
        for (final span in summary)
          Span(span.text, marks: {...span.marks, Mark.strong}, link: span.link),
      ],
    ),
    ...children,
  ]),
  CodeBlock(:final text, :final language) => _code(text, language),
  ImageBlock(:final url, :final alt) => '![${_escape(alt)}](${_url(url)})',
  DividerBlock() => '---',
  TableBlock() => _table(block),
  EmbedBlock(:final children) => _blocks(children),
};

String _list(ListBlock list) {
  // A list stays tight unless an item holds more than one text block.
  final loose = list.items.any(
    (item) => item.children.where((child) => child is! ListBlock).length > 1,
  );
  final items = [
    for (final (index, item) in list.items.indexed)
      _item(
        item,
        list.ordered ? '${list.start + index}. ' : '- ',
        loose: loose,
      ),
  ];
  return items.join(loose ? '\n\n' : '\n');
}

String _item(ListItem item, String marker, {required bool loose}) {
  final task = switch (item.checked) {
    true => '[x] ',
    false => '[ ] ',
    null => '',
  };
  final parts = [for (final child in item.children) _block(child)]
      .where((text) => text.isNotEmpty);
  final body = parts.join(loose ? '\n\n' : '\n');
  final pad = ' ' * marker.length;
  final lines = '$task$body'.split('\n');
  return [
    '$marker${lines.first}'.trimRight(),
    for (final line in lines.skip(1))
      if (line.isEmpty) '' else '$pad$line',
  ].join('\n');
}

String _quote(String text) => [
  for (final line in text.split('\n'))
    if (line.isEmpty) '>' else '> $line',
].join('\n');

String _code(String text, String? language) {
  final longest = RegExp('`+')
      .allMatches(text)
      .fold(0, (max, match) => match[0]!.length > max ? match[0]!.length : max);
  final fence = '`' * (longest < 3 ? 3 : longest + 1);
  return '$fence${language ?? ''}\n$text\n$fence';
}

String _table(TableBlock table) {
  String row(List<TableCell> cells) => [
    '|',
    for (final cell in cells)
      ' ${_inline([for (final block in cell.children)
        if (block is ParagraphBlock) ...block.spans], breaks: false)} |',
  ].join();

  final header = table.headerRows > 0
      ? table.rows.first
      : [for (final _ in table.columns) TableCell(children: const [])];
  final body = table.headerRows > 0 ? table.rows.skip(1) : table.rows;
  return [
    row(header),
    [
      '|',
      for (final column in table.columns)
        switch (column) {
          ColumnAlignment.start => ' --- |',
          ColumnAlignment.center => ' :---: |',
          ColumnAlignment.end => ' ---: |',
        },
    ].join(),
    for (final cells in body) row(cells),
  ].join('\n');
}

/// The marks Markdown can write, outermost first. Code is innermost
/// because nothing can nest inside a code span.
const _written = [Mark.strong, Mark.emphasis, Mark.strikethrough, Mark.code];

const _delimiters = {
  Mark.strong: '**',
  Mark.emphasis: '*',
  Mark.strikethrough: '~~',
};

/// Writes [spans] with a stack of open marks, so a mark shared by
/// neighboring spans stays open across them. Delimiters always sit next to
/// text, never whitespace, so they flank the way CommonMark needs.
String _inline(List<Span> spans, {bool breaks = true}) {
  final out = StringBuffer();
  // Open marks, outermost first; a link counts as one outermost entry.
  final open = <Object>[];
  var pending = '';

  void close(Object entry) {
    out.write(switch (entry) {
      final Uri url => '](${_url(url)})',
      final Mark mark => _delimiters[mark]!,
      _ => '',
    });
  }

  void closeTo(int depth) {
    while (open.length > depth) {
      close(open.removeLast());
    }
  }

  final lineBreak = breaks ? '\\\n' : ' ';
  String lines(String text) => text.replaceAll('\n', lineBreak);

  for (final span in spans) {
    final text = span.text;
    final core = text.trim();
    if (core.isEmpty) {
      pending += lines(text);
      continue;
    }
    final start = text.indexOf(core);
    final lead = lines(text.substring(0, start));
    final trail = lines(text.substring(start + core.length));
    final wanted = <Object>[
      ?span.link,
      for (final mark in _written)
        if (mark != Mark.code && span.marks.contains(mark)) mark,
    ];
    var keep = 0;
    while (keep < open.length &&
        keep < wanted.length &&
        open[keep] == wanted[keep]) {
      keep++;
    }
    closeTo(keep);
    out.write(pending + lead);
    pending = trail;
    for (final entry in wanted.skip(keep)) {
      open.add(entry);
      out.write(entry is Uri ? '[' : _delimiters[entry as Mark]);
    }
    out.write(
      span.marks.contains(Mark.code)
          ? _codeSpan(core.replaceAll('\n', ' '))
          : lines(_escape(core)),
    );
  }
  closeTo(0);
  out.write(pending);
  return _escapeLineStarts(out.toString()).trim();
}

String _codeSpan(String text) {
  final longest = RegExp('`+')
      .allMatches(text)
      .fold(0, (max, match) => match[0]!.length > max ? match[0]!.length : max);
  final ticks = '`' * (longest + 1);
  final pad = text.startsWith('`') || text.endsWith('`') ? ' ' : '';
  return '$ticks$pad$text$pad$ticks';
}

final _special = RegExp(r'[\\`*_\[\]<>&~|]');

String _escape(String text) =>
    text.replaceAllMapped(_special, (match) => '\\${match[0]}');

final _lineStart = RegExp(r'^( {0,3})([#+\-=]|\d+(?=[.)]))', multiLine: true);

/// Escapes what would start a heading, list or setext underline at the
/// start of a line.
String _escapeLineStarts(String text) =>
    text.replaceAllMapped(_lineStart, (match) {
      final marker = match[2]!;
      return RegExp(r'^\d').hasMatch(marker)
          ? '${match[1]}$marker\\'
          : '${match[1]}\\$marker';
    });

/// A link destination. One with parentheses or spaces goes in angle
/// brackets, which keep it exactly.
String _url(Uri url) {
  final text = url.toString();
  return text.contains(RegExp(r'[\s()]')) ? '<$text>' : text;
}
