import 'package:markdown/markdown.dart' as md;
import 'package:meta/meta.dart';
import 'package:tagflow/src/model/blocks.dart';
import 'package:tagflow/src/model/document.dart';
import 'package:tagflow/src/model/span.dart';
import 'package:tagflow/src/policy/content_policy.dart';

// Synthetic tags that keep raw HTML apart from Markdown text in the parsed
// tree. They never reach the document.
const _rawInlineTag = 'x-tagflow-raw-html';
const _rawBlockTag = 'x-tagflow-raw-html-block';

const _blockTags = {
  'p',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'ul',
  'ol',
  'blockquote',
  'pre',
  'hr',
  'table',
  'div',
  'section',
  _rawBlockTag,
};

const _tones = {
  'note': CalloutTone.note,
  'tip': CalloutTone.tip,
  'important': CalloutTone.important,
  'warning': CalloutTone.warning,
  'caution': CalloutTone.caution,
};

/// Converts GitHub-flavored Markdown into a [TagflowDocument].
///
/// Supports headings, paragraphs, emphasis, strong, strikethrough, inline
/// code, links, ordered and unordered lists, task lists, block quotes,
/// GitHub alerts (as [CalloutBlock]s), fenced and indented code, thematic
/// breaks, images and tables. An image inside a paragraph becomes its own
/// [ImageBlock] and splits the paragraph around it. Raw HTML is dropped, or
/// kept as a [ContentPolicy.placeholder] with source `html`.
///
/// Every link and image URL goes through [policy]: a rejected link keeps its
/// text, a rejected image becomes a placeholder or disappears. The policy's
/// `maxDepth` and `maxBlocks` limits apply too.
///
/// Ids are deterministic: the top-level block made from the n-th Markdown
/// block is `b<n>`, and nested blocks extend their parent's id (`b2.0`,
/// `b2.0.1`). Appending text therefore never changes the ids of earlier
/// blocks, which is what `MarkdownStream` relies on.
@immutable
final class MarkdownAdapter {
  /// Creates a Markdown adapter that applies [policy].
  const MarkdownAdapter({this.policy = const ContentPolicy()});

  /// The policy applied to links, images, raw HTML and document size.
  final ContentPolicy policy;

  /// Parses [markdown] into a document at revision 0.
  TagflowDocument parse(String markdown) => TagflowDocument(
    blocks: [for (final group in parseMarkdownBlocks(this, markdown)) ...group],
  );
}

/// The blocks made from each top-level Markdown block of [markdown], as if
/// it started at Markdown block [firstIndex] of a larger text whose earlier
/// blocks already used [usedBlocks] of the policy's block budget.
///
/// Entry `i` holds the blocks for Markdown block `firstIndex + i`; it is
/// empty when the policy dropped that block. Used by `MarkdownStream` to
/// re-parse only the open tail of a stream.
@internal
List<List<Block>> parseMarkdownBlocks(
  MarkdownAdapter adapter,
  String markdown, {
  int firstIndex = 0,
  int usedBlocks = 0,
}) {
  final document = md.Document(
    extensionSet: md.ExtensionSet.gitHubFlavored,
    blockSyntaxes: const [md.AlertBlockSyntax(), _RawHtmlBlockSyntax()],
    inlineSyntaxes: [_RawInlineHtmlSyntax()],
    encodeHtml: false,
  );
  final nodes = document.parse(markdown);
  final builder = _Builder(adapter.policy, usedBlocks);
  return [
    for (final (index, node) in _blockNodes(nodes).indexed)
      List.unmodifiable(builder.block(node, 'b${firstIndex + index}', 1)),
  ];
}

/// Groups loose inline nodes (as in a tight list item) into paragraphs so
/// that every entry is one block-level node.
List<md.Node> _blockNodes(List<md.Node> nodes) {
  final result = <md.Node>[];
  List<md.Node>? inline;
  for (final node in nodes) {
    if (node is md.Element && _blockTags.contains(node.tag)) {
      inline = null;
      result.add(node);
    } else if (node is md.Text && node.text.trim().isEmpty && inline == null) {
      continue;
    } else {
      if (inline == null) {
        inline = [];
        result.add(md.Element('p', inline));
      }
      inline.add(node);
    }
  }
  return result;
}

final class _Builder {
  _Builder(this.policy, this.used);

  final ContentPolicy policy;
  int used;

  /// Whether a block at [depth] fits the policy limits. Counts it when so.
  bool _admit(int depth) {
    if (used >= policy.maxBlocks || depth > policy.maxDepth) return false;
    used++;
    return true;
  }

  List<Block> _rejected(String id, int depth) {
    if (used >= policy.maxBlocks) return const [];
    final placeholder = policy.placeholder(id: id, source: 'depth');
    return placeholder == null ? const [] : [placeholder];
  }

  List<Block> _children(List<md.Node> nodes, String id, int depth) => [
    for (final (index, node) in _blockNodes(nodes).indexed)
      ...block(node, '$id.$index', depth + 1),
  ];

  List<Block> block(md.Node node, String id, int depth) {
    if (node is! md.Element) return const [];
    final tag = node.tag;
    if (tag == 'p') return _paragraph(node.children ?? const [], id, depth);
    if (tag == 'section') {
      // Footnote definitions: keep their content in place.
      return _children(node.children ?? const [], id, depth - 1);
    }
    if (tag == _rawBlockTag) {
      if (!_admit(depth)) return _rejected(id, depth);
      final placeholder = policy.placeholder(id: id, source: 'html');
      return placeholder == null ? const [] : [placeholder];
    }
    if (!_admit(depth)) return _rejected(id, depth);
    final children = node.children ?? const <md.Node>[];
    return switch (tag) {
      'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6' => [
        HeadingBlock(
          id: id,
          level: int.parse(tag.substring(1)),
          spans: _spans(children),
        ),
      ],
      'ul' || 'ol' => [
        ListBlock(
          id: id,
          ordered: tag == 'ol',
          start: int.tryParse(node.attributes['start'] ?? '') ?? 1,
          items: [
            for (final (index, item)
                in children.whereType<md.Element>().indexed)
              ?_item(item, '$id.$index', depth + 1),
          ],
        ),
      ],
      'blockquote' => [
        QuoteBlock(id: id, children: _children(children, id, depth)),
      ],
      'div' => [_callout(node, id, depth)],
      'pre' => [_code(node, id)],
      'hr' => [DividerBlock(id: id)],
      'table' => [_table(node, id, depth)],
      _ => const [],
    };
  }

  ListItem? _item(md.Element node, String id, int depth) {
    if (!_admit(depth)) return null;
    var children = node.children ?? const <md.Node>[];
    bool? checked;
    final first = children.firstOrNull;
    if (_isCheckbox(first)) {
      checked = _checked(first! as md.Element);
      children = children.skip(1).toList();
    } else if (first is md.Element && first.tag == 'p') {
      // Loose task lists wrap the checkbox in the first paragraph.
      final inner = first.children ?? const <md.Node>[];
      if (_isCheckbox(inner.firstOrNull)) {
        checked = _checked(inner.first as md.Element);
        children = [
          md.Element('p', inner.skip(1).toList()),
          ...children.skip(1),
        ];
      }
    }
    return ListItem(
      id: id,
      checked: checked,
      children: _children(children, id, depth),
    );
  }

  CalloutBlock _callout(md.Element node, String id, int depth) {
    final classes = (node.attributes['class'] ?? '').split(' ');
    final tone = classes
        .map((name) => _tones[name.replaceFirst('markdown-alert-', '')])
        .nonNulls
        .firstOrNull;
    // The first child is the title paragraph the alert syntax adds.
    final content = (node.children ?? const <md.Node>[]).skip(1).toList();
    return CalloutBlock(
      id: id,
      tone: tone ?? CalloutTone.note,
      children: _children(content, id, depth),
    );
  }

  CodeBlock _code(md.Element node, String id) {
    final code = node.children?.whereType<md.Element>().firstOrNull;
    var text = (code ?? node).textContent;
    if (text.endsWith('\n')) text = text.substring(0, text.length - 1);
    final language = (code?.attributes['class'] ?? '')
        .split(' ')
        .where((name) => name.startsWith('language-'))
        .map((name) => name.substring('language-'.length))
        .where((name) => name.isNotEmpty)
        .firstOrNull;
    return CodeBlock(id: id, text: text, language: language);
  }

  TableBlock _table(md.Element node, String id, int depth) {
    var headerRows = 0;
    final rows = <md.Element>[];
    for (final section in node.children ?? const <md.Node>[]) {
      if (section is! md.Element) continue;
      final sectionRows = section.tag == 'tr'
          ? [section]
          : section.children?.whereType<md.Element>() ?? const [];
      rows.addAll(sectionRows);
      if (section.tag == 'thead') headerRows += sectionRows.length;
    }
    final header = rows.firstOrNull?.children?.whereType<md.Element>();
    final columns = [
      for (final cell in header ?? const <md.Element>[]) _alignment(cell),
    ];
    return TableBlock(
      id: id,
      columns: columns,
      headerRows: headerRows,
      rows: [
        for (final (r, row) in rows.indexed)
          [
            for (var c = 0; c < columns.length; c++)
              _cell(
                row.children?.whereType<md.Element>().elementAtOrNull(c),
                '$id.$r.$c',
                depth + 1,
              ),
          ],
      ],
    );
  }

  TableCell _cell(md.Element? node, String id, int depth) =>
      TableCell(children: _paragraph(node?.children ?? const [], id, depth));

  /// A paragraph of [nodes], split around any images in it. The first piece
  /// takes [id]; later pieces extend it (`$id.1`, `$id.2`, ...).
  List<Block> _paragraph(List<md.Node> nodes, String id, int depth) {
    final pieces = <Object>[];
    final spans = <Span>[];
    void flush() {
      if (spans.any((span) => span.text.trim().isNotEmpty)) {
        pieces.add(_trim(spans));
      }
      spans.clear();
    }

    _inline(nodes, const {}, null, spans, (image) {
      flush();
      pieces.add(image);
    });
    flush();

    final blocks = <Block>[];
    for (final (index, piece) in pieces.indexed) {
      final pieceId = index == 0 ? id : '$id.$index';
      if (!_admit(depth)) {
        blocks.addAll(_rejected(pieceId, depth));
      } else if (piece is md.Element) {
        if (_image(piece, pieceId) case final image?) blocks.add(image);
      } else {
        blocks.add(ParagraphBlock(id: pieceId, spans: piece as List<Span>));
      }
    }
    return blocks;
  }

  Block? _image(md.Element node, String id) {
    final url = policy.image(node.attributes['src'] ?? '');
    if (url == null) return policy.placeholder(id: id, source: 'image');
    return ImageBlock(id: id, url: url, alt: node.attributes['alt'] ?? '');
  }

  List<Span> _spans(List<md.Node> nodes) {
    final spans = <Span>[];
    _inline(nodes, const {}, null, spans, null);
    return _trim(spans);
  }

  /// Appends the spans of [nodes] to [out], merging neighbours with the same
  /// marks and link. Images go to [onImage], or become their alt text when
  /// it is null.
  void _inline(
    List<md.Node> nodes,
    Set<Mark> marks,
    Uri? link,
    List<Span> out,
    void Function(md.Element image)? onImage,
  ) {
    void add(String text) {
      if (text.isEmpty) return;
      final last = out.lastOrNull;
      if (last != null &&
          last.link == link &&
          last.marks.length == marks.length &&
          last.marks.containsAll(marks)) {
        out[out.length - 1] = Span(last.text + text, marks: marks, link: link);
      } else {
        out.add(Span(text, marks: marks, link: link));
      }
    }

    for (final node in nodes) {
      if (node is md.Text) {
        add(node.text.replaceAll('\n', ' '));
        continue;
      }
      if (node is! md.Element) continue;
      final children = node.children ?? const <md.Node>[];
      void nest(Set<Mark> extra, [Uri? target]) =>
          _inline(children, {...marks, ...extra}, target ?? link, out, onImage);
      switch (node.tag) {
        case 'br':
          add('\n');
        case 'img':
          if (onImage != null) {
            onImage(node);
          } else {
            add(node.attributes['alt'] ?? '');
          }
        case 'input' || _rawInlineTag:
          // Task checkboxes are read from the list item; raw HTML tags are
          // dropped and the text between them kept.
          break;
        case 'code':
          _inline(children, {...marks, Mark.code}, link, out, null);
        case 'strong':
          nest(const {Mark.strong});
        case 'em':
          nest(const {Mark.emphasis});
        case 'del':
          nest(const {Mark.strikethrough});
        case 'sup':
          nest(const {Mark.superscript});
        case 'sub':
          nest(const {Mark.subscript});
        case 'a':
          // A rejected link keeps its text.
          final target = policy.link(node.attributes['href'] ?? '');
          _inline(children, marks, target, out, onImage);
        default:
          nest(const {});
      }
    }
  }
}

/// Removes the leading and trailing whitespace of a run of [spans], keeping
/// hard line breaks inside it.
List<Span> _trim(List<Span> spans) {
  final result = [...spans];
  while (result.isNotEmpty) {
    final first = result.first;
    final text = first.text.replaceFirst(RegExp(r'^[ \t]+'), '');
    if (text.isNotEmpty) {
      result[0] = Span(text, marks: first.marks, link: first.link);
      break;
    }
    result.removeAt(0);
  }
  while (result.isNotEmpty) {
    final last = result.last;
    final text = last.text.replaceFirst(RegExp(r'[ \t]+$'), '');
    if (text.isNotEmpty) {
      result[result.length - 1] = Span(
        text,
        marks: last.marks,
        link: last.link,
      );
      break;
    }
    result.removeLast();
  }
  return result;
}

bool _isCheckbox(md.Node? node) =>
    node is md.Element &&
    node.tag == 'input' &&
    node.attributes['type'] == 'checkbox';

bool _checked(md.Element checkbox) =>
    checkbox.attributes.containsKey('checked');

ColumnAlignment _alignment(md.Element cell) {
  final align =
      cell.attributes['align'] ??
      RegExp(r'text-align:\s*(\w+)')
          .firstMatch(cell.attributes['style'] ?? '')
          ?.group(1);
  return switch (align) {
    'center' => ColumnAlignment.center,
    'right' => ColumnAlignment.end,
    _ => ColumnAlignment.start,
  };
}

final class _RawInlineHtmlSyntax extends md.InlineHtmlSyntax {
  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.empty(_rawInlineTag));
    return true;
  }
}

final class _RawHtmlBlockSyntax extends md.HtmlBlockSyntax {
  const _RawHtmlBlockSyntax();

  @override
  md.Node parse(md.BlockParser parser) {
    super.parse(parser);
    return md.Element.empty(_rawBlockTag);
  }
}
