import 'package:meta/meta.dart';
import 'package:tagflow/src/model/blocks.dart';
import 'package:tagflow/src/model/document.dart';
import 'package:tagflow/src/model/span.dart';

/// Rules for content that comes from outside the app: which URLs links and
/// images may use, which embeds may appear and how large a document may be.
///
/// Every adapter applies a policy, and decoded JSON should pass through
/// [apply] before it renders. The defaults allow `http`, `https` and
/// `mailto` links, remote images but no `data:` images, every embed type,
/// and drop what they reject rather than keeping a placeholder.
@immutable
final class ContentPolicy {
  /// Creates a policy. The defaults suit untrusted content.
  const ContentPolicy({
    this.allowedSchemes = const {'http', 'https', 'mailto'},
    this.allowRemoteImages = true,
    this.allowDataImages = false,
    this.allowedEmbedTypes,
    this.keepPlaceholders = false,
    this.baseUrl,
    this.maxDepth = 64,
    this.maxBlocks = 50000,
  }) : assert(maxDepth > 0, 'maxDepth must be positive'),
       assert(maxBlocks > 0, 'maxBlocks must be positive');

  /// The URL schemes links and images may use, in lower case.
  final Set<String> allowedSchemes;

  /// Whether images may load over `http` or `https`.
  final bool allowRemoteImages;

  /// Whether images may use `data:image/...` URLs.
  final bool allowDataImages;

  /// The embed types allowed, or null to allow every type.
  ///
  /// [EmbedBlock.unsupported] placeholders are governed by
  /// [keepPlaceholders] instead.
  final Set<String>? allowedEmbedTypes;

  /// Whether rejected content becomes an [EmbedBlock.unsupported]
  /// placeholder instead of disappearing.
  final bool keepPlaceholders;

  /// The URL relative links and images resolve against. Without it,
  /// relative images are dropped and relative links are kept as they are.
  final Uri? baseUrl;

  /// How deeply blocks may nest. Deeper blocks are dropped.
  final int maxDepth;

  /// How many blocks a document may hold. Blocks past the limit are dropped.
  final int maxBlocks;

  /// Returns the URL a link to [raw] should open, or null to drop the link
  /// and keep its text.
  Uri? link(String raw) {
    final uri = _parse(raw);
    if (uri == null) return null;
    if (!uri.hasScheme) {
      if (uri.hasAuthority) return null;
      final base = baseUrl;
      return base == null ? uri : _link(base.resolveUri(uri));
    }
    return _link(uri);
  }

  Uri? _link(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'data') return null;
    return allowedSchemes.contains(scheme) ? uri : null;
  }

  /// Returns the URL an image at [raw] should load from, or null to reject
  /// the image.
  Uri? image(String raw) {
    var uri = _parse(raw);
    if (uri == null) return null;
    if (!uri.hasScheme) {
      final base = baseUrl;
      if (base == null || uri.hasAuthority) return null;
      uri = base.resolveUri(uri);
    }
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'data') {
      return allowDataImages && raw.trim().startsWith('data:image/')
          ? uri
          : null;
    }
    if ((scheme == 'http' || scheme == 'https') && !allowRemoteImages) {
      return null;
    }
    return allowedSchemes.contains(scheme) ? uri : null;
  }

  /// Whether an embed of [type] may appear.
  bool allowsEmbed(String type) =>
      type == EmbedBlock.unsupported ? keepPlaceholders : _allowsType(type);

  bool _allowsType(String type) => allowedEmbedTypes?.contains(type) ?? true;

  /// A placeholder for rejected content, or null when this policy drops it.
  ///
  /// [source] names what was rejected, such as `video` or `image`.
  EmbedBlock? placeholder({required String id, required String source}) =>
      keepPlaceholders
      ? EmbedBlock(
          id: id,
          type: EmbedBlock.unsupported,
          attributes: {'source': source},
        )
      : null;

  /// Returns [document] with everything this policy rejects removed or
  /// replaced by placeholders. Its revision is unchanged.
  TagflowDocument apply(TagflowDocument document) => TagflowDocument(
    blocks: _Sanitizer(this).blocks(document.blocks, 1),
    revision: document.revision,
  );
}

final class _Sanitizer {
  _Sanitizer(this.policy) : budget = policy.maxBlocks;

  final ContentPolicy policy;
  int budget;

  List<Block> blocks(List<Block> blocks, int depth) {
    final kept = <Block>[];
    for (final block in blocks) {
      if (budget == 0) break;
      if (depth > policy.maxDepth) {
        final stub = policy.placeholder(id: block.id, source: 'depth');
        if (stub != null) kept.add(stub);
        continue;
      }
      budget--;
      final clean = this.block(block, depth);
      if (clean != null) kept.add(clean);
    }
    return kept;
  }

  List<Span> spans(List<Span> spans) => [
    for (final span in spans)
      if (span.link case final target?)
        Span(span.text, marks: span.marks, link: policy.link('$target'))
      else
        span,
  ];

  Block? block(Block block, int depth) {
    List<Block> inner(List<Block> children) => blocks(children, depth + 1);
    return switch (block) {
      ParagraphBlock(:final id) => ParagraphBlock(
        id: id,
        spans: spans(block.spans),
      ),
      HeadingBlock(:final id, :final level) => HeadingBlock(
        id: id,
        level: level,
        spans: spans(block.spans),
      ),
      ListBlock() => block.withChildren(inner(block.items)),
      ListItem() => block.withChildren(inner(block.children)),
      QuoteBlock() => block.withChildren(inner(block.children)),
      CalloutBlock(:final id, :final tone) => CalloutBlock(
        id: id,
        tone: tone,
        title: spans(block.title),
        children: inner(block.children),
      ),
      DisclosureBlock(:final id, :final initiallyExpanded) => DisclosureBlock(
        id: id,
        summary: spans(block.summary),
        initiallyExpanded: initiallyExpanded,
        children: inner(block.children),
      ),
      CodeBlock() || DividerBlock() => block,
      ImageBlock(:final id, :final url, :final alt) => switch (policy.image(
        '$url',
      )) {
        null => policy.placeholder(id: id, source: 'image'),
        final allowed => ImageBlock(
          id: id,
          url: allowed,
          alt: alt,
          width: block.width,
          height: block.height,
        ),
      },
      TableBlock(:final id, :final columns, :final headerRows) => TableBlock(
        id: id,
        columns: columns,
        headerRows: headerRows,
        rows: [
          for (final row in block.rows)
            [for (final cell in row) TableCell(children: inner(cell.children))],
        ],
      ),
      EmbedBlock(:final id, :final type) =>
        policy.allowsEmbed(type)
            ? block.withChildren(inner(block.children))
            : policy.placeholder(id: id, source: type),
    };
  }
}

Uri? _parse(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  return Uri.tryParse(trimmed);
}
