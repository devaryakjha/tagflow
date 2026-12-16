import 'package:collection/collection.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:meta/meta.dart';
import 'package:tagflow/src/model/blocks.dart';
import 'package:tagflow/src/model/document.dart';
import 'package:tagflow/src/model/span.dart';
import 'package:tagflow/src/policy/content_policy.dart';

/// Reads HTML into a [TagflowDocument].
///
/// The adapter keeps the semantics of the markup and nothing else: inline
/// styles, classes (other than a code block's `language-*` class) and other
/// presentational attributes are ignored. Elements it does not know are
/// transparent, so their content is kept. Content in [blockedTags] is
/// removed, or replaced by a placeholder when the [policy] keeps them.
///
/// Every link and image goes through [policy], and the document honors its
/// depth and size limits. Block ids come from an element's `id` attribute
/// when it is present and unique, and otherwise from the block's position,
/// such as `b0` for the first top-level block and `b0.1` for the second
/// block inside it.
@immutable
final class HtmlAdapter {
  /// Creates an HTML adapter that applies [policy] and removes the content
  /// of [blockedTags].
  const HtmlAdapter({
    this.policy = const ContentPolicy(),
    this.blockedTags = HtmlAdapter.defaultBlockedTags,
  });

  /// The tags whose content is removed by default: scripts, styles, frames,
  /// plugins and form controls.
  ///
  /// A checkbox `input` at the start of a list item is still read as the
  /// item's task state.
  static const defaultBlockedTags = {
    'script',
    'style',
    'iframe',
    'object',
    'embed',
    'form',
    'input',
    'button',
    'textarea',
    'select',
  };

  /// The content policy applied to links, images, placeholders and limits.
  final ContentPolicy policy;

  /// The lower-case tag names whose content is removed.
  final Set<String> blockedTags;

  /// Parses [html], a fragment or a whole document, into a document at
  /// revision 0.
  ///
  /// Only the body is read, so a full document's `head` is ignored.
  TagflowDocument parse(String html) {
    final body = html_parser.parse(html).body;
    if (body == null) return TagflowDocument.empty();
    return TagflowDocument(blocks: _Reader(this).read(body));
  }
}

/// Elements that end the current paragraph but are otherwise transparent.
const _blockTransparent = {
  'address',
  'article',
  'aside',
  'center',
  'dd',
  'div',
  'dl',
  'dt',
  'fieldset',
  'figcaption',
  'figure',
  'footer',
  'header',
  'hgroup',
  'legend',
  'main',
  'nav',
  'search',
  'section',
};

/// Elements whose content is never shown, so they are skipped silently.
const _skipped = {'template', 'head', 'title', 'meta', 'link', 'base'};

/// Media whose fallback content is not read: they become a placeholder when
/// the policy keeps one.
const _media = {'video', 'audio', 'canvas', 'svg', 'math'};

const _markTags = {
  'strong': Mark.strong,
  'b': Mark.strong,
  'em': Mark.emphasis,
  'i': Mark.emphasis,
  'u': Mark.underline,
  'ins': Mark.underline,
  's': Mark.strikethrough,
  'del': Mark.strikethrough,
  'strike': Mark.strikethrough,
  'code': Mark.code,
  'kbd': Mark.code,
  'samp': Mark.code,
  'sup': Mark.superscript,
  'sub': Mark.subscript,
};

/// Guards the recursion over transparent elements, which the policy's block
/// depth does not limit. Content nested deeper than this is dropped.
const _maxElementDepth = 512;

/// The shape of a generated id, reserved so authored ids never collide with
/// one.
final _pathId = RegExp(r'^b\d+(\.\d+)*$');

/// HTML whitespace (U+0009, U+000A, U+000C, U+000D and U+0020).
final _whitespace = RegExp('[ \t\n\r\f]+');

final _dimension = RegExp(r'^\s*(\d+(?:\.\d+)?)');

final class _Style {
  const _Style(this.marks, this.link);

  static const none = _Style({}, null);

  final Set<Mark> marks;
  final Uri? link;

  _Style mark(Mark mark) => _Style({...marks, mark}, link);
}

/// Where a list of blocks is being built, with the prefix for their ids.
final class _Scope {
  _Scope(this.path, this.depth);

  final String path;
  final int depth;
  final blocks = <Block>[];

  String get nextPath =>
      path.isEmpty ? 'b${blocks.length}' : '$path.${blocks.length}';

  _Scope inner(String path) => _Scope(path, depth + 1);
}

final class _Run {
  _Run(String text, this.style) : text = StringBuffer(text);

  final StringBuffer text;
  final _Style style;

  bool sameStyle(_Style other) =>
      other.link == style.link &&
      const SetEquality<Mark>().equals(other.marks, style.marks);
}

/// Collects inline text into flat, merged spans, collapsing whitespace the
/// way CSS `white-space: normal` does.
final class _Spans {
  final _runs = <_Run>[];

  /// Whether a leading space is dropped: at the start of a line or after a
  /// space that is already kept.
  bool _skipSpace = true;

  void text(String raw, _Style style) {
    var text = raw.replaceAll(_whitespace, ' ');
    if (_skipSpace && text.startsWith(' ')) text = text.substring(1);
    if (text.isEmpty) return;
    _skipSpace = text.endsWith(' ');
    _append(text, style);
  }

  void lineBreak(_Style style) {
    _trimTrailing();
    _append('\n', style);
    _skipSpace = true;
  }

  void _append(String text, _Style style) {
    if (_runs.lastOrNull case final last? when last.sameStyle(style)) {
      last.text.write(text);
    } else {
      _runs.add(_Run(text, style));
    }
  }

  void _trimTrailing() {
    while (_runs.isNotEmpty) {
      final last = _runs.last;
      final text = last.text.toString();
      if (!text.endsWith(' ')) return;
      last.text
        ..clear()
        ..write(text.substring(0, text.length - 1));
      if (last.text.isNotEmpty) return;
      _runs.removeLast();
    }
  }

  List<Span> take() {
    _trimTrailing();
    final spans = [
      for (final run in _runs)
        Span('${run.text}', marks: run.style.marks, link: run.style.link),
    ];
    _runs.clear();
    _skipSpace = true;
    return spans;
  }
}

/// A run of inline content that becomes text blocks through [sink] each
/// time a block element interrupts it.
final class _Text {
  _Text(this.sink);

  final void Function(List<Span> spans) sink;
  final spans = _Spans();

  void flush() {
    final taken = spans.take();
    if (taken.isNotEmpty) sink(taken);
  }
}

final class _Reader {
  _Reader(this.adapter) : _budget = adapter.policy.maxBlocks;

  final HtmlAdapter adapter;
  final _authoredIds = <String>{};
  int _budget;

  ContentPolicy get policy => adapter.policy;

  List<Block> read(dom.Element body) {
    final root = _Scope('', 1);
    _flow(body.nodes, root, 0);
    return root.blocks;
  }

  /// Reads [nodes] as flow content into [scope], wrapping loose inline
  /// content in paragraphs.
  void _flow(List<dom.Node> nodes, _Scope scope, int level) {
    final text = _paragraphs(scope, null);
    for (final node in nodes) {
      _node(node, scope, text, _Style.none, level);
    }
    text.flush();
  }

  /// A text run that becomes paragraphs in [scope]. The first one takes the
  /// id of [owner].
  _Text _paragraphs(_Scope scope, dom.Element? owner) {
    var element = owner;
    return _Text((spans) {
      _add(scope, element, (id, _) => ParagraphBlock(id: id, spans: spans));
      element = null;
    });
  }

  /// Adds the block [build] makes to [scope], within the policy limits.
  ///
  /// [build] gets the block's id and the scope for its children, and may
  /// return null to drop the block.
  void _add(
    _Scope scope,
    dom.Element? element,
    Block? Function(String id, _Scope inner) build,
  ) {
    final path = scope.nextPath;
    if (scope.depth > policy.maxDepth) {
      if (_budget > 0) {
        if (policy.placeholder(id: path, source: 'depth') case final stub?) {
          _budget--;
          scope.blocks.add(stub);
        }
      }
      return;
    }
    if (_budget <= 0) return;
    _budget--;
    final block = build(_id(element, path), scope.inner(path));
    if (block == null) {
      _budget++;
    } else {
      scope.blocks.add(block);
    }
  }

  String _id(dom.Element? element, String path) {
    final authored = element?.attributes['id']?.trim();
    if (authored == null || authored.isEmpty) return path;
    // Generated ids are reserved, so a later block can always use its own.
    if (_pathId.hasMatch(authored)) return path;
    return _authoredIds.add(authored) ? authored : path;
  }

  void _placeholder(_Scope scope, _Text text, String source) {
    if (!policy.keepPlaceholders) return;
    text.flush();
    _add(scope, null, (id, _) => policy.placeholder(id: id, source: source));
  }

  void _node(dom.Node node, _Scope scope, _Text text, _Style style, int level) {
    if (node is dom.Text) {
      text.spans.text(node.data, style);
      return;
    }
    if (node is! dom.Element || level > _maxElementDepth) return;
    final tag = node.localName ?? '';
    final next = level + 1;

    void children(_Style style) {
      for (final child in node.nodes) {
        _node(child, scope, text, style, next);
      }
    }

    if (_skipped.contains(tag)) return;
    if (adapter.blockedTags.contains(tag)) {
      _placeholder(scope, text, tag);
      return;
    }
    if (_media.contains(tag)) {
      _placeholder(scope, text, tag);
      return;
    }
    if (_markTags[tag] case final mark?) {
      children(style.mark(mark));
      return;
    }
    switch (tag) {
      case 'br':
        text.spans.lineBreak(style);
      case 'a':
        final href = node.attributes['href'];
        // A rejected or missing href keeps the text without a link.
        children(_Style(style.marks, href == null ? null : policy.link(href)));
      case 'img':
        // Images are blocks in the model, so an inline image ends the
        // paragraph around it, and an image inside a link loses the link.
        text.flush();
        _image(node, scope);
      case 'p':
        text.flush();
        _inline(node, scope, style, next, _paragraphs(scope, node));
      case 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
        text.flush();
        final level = int.parse(tag.substring(1));
        var owner = node as dom.Element?;
        final heading = _Text((spans) {
          _add(
            scope,
            owner,
            (id, _) => HeadingBlock(id: id, level: level, spans: spans),
          );
          owner = null;
        });
        _inline(node, scope, style, next, heading);
      case 'ul' || 'ol':
        text.flush();
        _list(node, scope, next);
      case 'blockquote':
        text.flush();
        _add(scope, node, (id, inner) {
          _flow(node.nodes, inner, next);
          return QuoteBlock(id: id, children: inner.blocks);
        });
      case 'pre':
        text.flush();
        _add(
          scope,
          node,
          (id, _) =>
              CodeBlock(id: id, text: _code(node), language: _lang(node)),
        );
      case 'hr':
        text.flush();
        _add(scope, node, (id, _) => DividerBlock(id: id));
      case 'table':
        text.flush();
        _table(node, scope, next);
      case 'details':
        text.flush();
        _details(node, scope, next);
      case _ when _blockTransparent.contains(tag):
        text.flush();
        children(style);
        text.flush();
      default:
        children(style);
    }
  }

  /// Reads the children of [element] into [text], then flushes it.
  void _inline(
    dom.Element element,
    _Scope scope,
    _Style style,
    int level,
    _Text text,
  ) {
    for (final child in element.nodes) {
      _node(child, scope, text, style, level);
    }
    text.flush();
  }

  void _image(dom.Element element, _Scope scope) {
    final src = element.attributes['src'];
    final url = src == null ? null : policy.image(src);
    _add(scope, element, (id, _) {
      if (url == null) return policy.placeholder(id: id, source: 'image');
      return ImageBlock(
        id: id,
        url: url,
        alt: element.attributes['alt'] ?? '',
        width: _size(element.attributes['width']),
        height: _size(element.attributes['height']),
      );
    });
  }

  void _list(dom.Element element, _Scope scope, int level) {
    _add(scope, element, (id, inner) {
      for (final child in element.children) {
        // Stray elements in a list, such as a nested `ul` written without
        // its `li`, are read as items of their own.
        _item(child, inner, level + 1);
      }
      if (inner.blocks.isEmpty) return null;
      return ListBlock(
        id: id,
        ordered: element.localName == 'ol',
        // `reversed` and the `value` of an item are not modeled.
        start: int.tryParse(element.attributes['start']?.trim() ?? '') ?? 1,
        items: inner.blocks.cast(),
      );
    });
  }

  void _item(dom.Element element, _Scope scope, int level) {
    final box = _taskBox(element);
    _add(scope, element, (id, inner) {
      final nodes = element.localName == 'li'
          ? element.nodes
          : <dom.Node>[element];
      _flow(nodes, inner, level);
      return ListItem(
        id: id,
        children: inner.blocks,
        checked: box?.attributes.containsKey('checked'),
      );
    });
  }

  /// The checkbox that starts [item], looking through a leading paragraph
  /// or label, or null when this is not a task item.
  ///
  /// The box is removed from the tree, so it is not read again.
  dom.Element? _taskBox(dom.Element item) {
    if (item.localName != 'li') return null;
    var parent = item;
    while (true) {
      final first = parent.nodes.firstWhereOrNull(
        (node) => node is! dom.Text || node.data.trim().isNotEmpty,
      );
      if (first is! dom.Element) return null;
      final tag = first.localName;
      if (tag == 'input') {
        if (first.attributes['type']?.toLowerCase() != 'checkbox') return null;
        first.remove();
        return first;
      }
      if (tag != 'p' && tag != 'label' && tag != 'span') return null;
      parent = first;
    }
  }

  void _table(dom.Element table, _Scope scope, int level) {
    // HTML has no caption in the model: it becomes a paragraph before the
    // table.
    for (final caption in table.children) {
      if (caption.localName == 'caption') _flow(caption.nodes, scope, level);
    }
    final head = <dom.Element>[];
    final body = <dom.Element>[];
    final foot = <dom.Element>[];
    for (final child in table.children) {
      switch (child.localName) {
        case 'thead':
          head.addAll(child.children.where((row) => row.localName == 'tr'));
        case 'tfoot':
          foot.addAll(child.children.where((row) => row.localName == 'tr'));
        case 'tbody':
          body.addAll(child.children.where((row) => row.localName == 'tr'));
        case 'tr':
          body.add(child);
      }
    }
    final rows = [...head, ...body, ...foot];
    if (rows.isEmpty) return;

    _add(scope, table, (id, inner) {
      // `colspan` and `rowspan` are ignored, a deviation from the HTML table
      // model: every cell fills one slot, and short rows are padded with
      // empty cells.
      final cells = [
        for (final (r, row) in rows.indexed)
          [
            for (final (c, cell) in _cells(row).indexed)
              TableCell(
                children: _cell(
                  cell,
                  _Scope('${inner.path}.$r.$c', inner.depth),
                  level,
                ),
              ),
          ],
      ];
      final width = cells.map((row) => row.length).max;
      if (width == 0) return null;
      var headerRows = head.length;
      if (head.isEmpty) {
        // Without a `thead`, leading rows of only `th` cells are headers.
        headerRows = rows.takeWhile((row) {
          final cells = _cells(row);
          return cells.isNotEmpty &&
              cells.every((cell) => cell.localName == 'th');
        }).length;
      }
      return TableBlock(
        id: id,
        columns: List.filled(width, ColumnAlignment.start),
        headerRows: headerRows,
        rows: [
          for (final row in cells)
            [
              ...row,
              for (var i = row.length; i < width; i++)
                TableCell(children: const []),
            ],
        ],
      );
    });
  }

  List<dom.Element> _cells(dom.Element row) => [
    for (final cell in row.children)
      if (cell.localName == 'td' || cell.localName == 'th') cell,
  ];

  List<Block> _cell(dom.Element cell, _Scope scope, int level) {
    _flow(cell.nodes, scope, level);
    return scope.blocks;
  }

  void _details(dom.Element element, _Scope scope, int level) {
    final summary = element.children.firstWhereOrNull(
      (child) => child.localName == 'summary',
    );
    _add(scope, element, (id, inner) {
      final spans = <Span>[];
      if (summary != null) {
        // Blocks inside the summary, which HTML allows only as headings,
        // are flattened into its text.
        final text = _Text(spans.addAll);
        for (final child in summary.nodes) {
          _summary(child, text, _Style.none, level);
        }
        text.flush();
      }
      _flow(
        element.nodes.where((node) => node != summary).toList(),
        inner,
        level,
      );
      return DisclosureBlock(
        id: id,
        // Browsers show "Details" when there is no summary.
        summary: spans.isEmpty ? [Span('Details')] : spans,
        initiallyExpanded: element.attributes.containsKey('open'),
        children: inner.blocks,
      );
    });
  }

  void _summary(dom.Node node, _Text text, _Style style, int level) {
    if (node is dom.Text) {
      text.spans.text(node.data, style);
      return;
    }
    if (node is! dom.Element || level > _maxElementDepth) return;
    final tag = node.localName ?? '';
    if (_skipped.contains(tag) ||
        _media.contains(tag) ||
        adapter.blockedTags.contains(tag)) {
      return;
    }
    if (tag == 'br') {
      text.spans.lineBreak(style);
      return;
    }
    final next = switch (tag) {
      'a' => _Style(style.marks, switch (node.attributes['href']) {
        final href? => policy.link(href),
        null => null,
      }),
      _ => switch (_markTags[tag]) {
        final mark? => style.mark(mark),
        null => style,
      },
    };
    for (final child in node.nodes) {
      _summary(child, text, next, level + 1);
    }
  }
}

/// The text of a `pre` element. The parser already drops a newline right
/// after the start tag, as the HTML spec says; one trailing newline is also
/// dropped, since a code block has no trailing blank line.
String _code(dom.Element pre) {
  final text = pre.text;
  return text.endsWith('\n') ? text.substring(0, text.length - 1) : text;
}

/// The language from a `language-x` or `lang-x` class on a `pre` or its
/// `code` child.
String? _lang(dom.Element pre) {
  final code = pre.children.firstWhereOrNull((e) => e.localName == 'code');
  for (final element in [pre, ?code]) {
    for (final name in element.classes) {
      for (final prefix in const ['language-', 'lang-']) {
        if (name.startsWith(prefix) && name.length > prefix.length) {
          return name.substring(prefix.length);
        }
      }
    }
  }
  return null;
}

/// A `width` or `height` attribute in pixels. Percentages and other units
/// are not modeled, so they read as unknown.
double? _size(String? raw) {
  if (raw == null || raw.trim().endsWith('%')) return null;
  final match = _dimension.firstMatch(raw);
  return match == null ? null : double.parse(match.group(1)!);
}
