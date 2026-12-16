import 'package:flutter/widgets.dart';
import 'package:tagflow/tagflow.dart' show Block, EmbedBlock;
import 'package:tagflow_flutter/src/block_context.dart';
import 'package:tagflow_flutter/src/builtins.dart';

/// Builds the widget for a [block] of type [B].
typedef TagflowBlockBuilder<B extends Block> =
    Widget Function(TagflowBlockContext context, B block);

/// Decides which widget renders each block of a document.
///
/// A registry is immutable; every method returns a new one. For each block
/// the first match wins, in this order:
///
/// 1. this registry's own builders: an embed builder for the block's
///    [EmbedBlock.type] (see [withEmbeds]), then builders added with
///    [override], the most recent first;
/// 2. the [extensions], in list order, each resolved the same way (a
///    tables or charts package ships its builders as one such registry);
/// 3. the built-in renderer for the block type;
/// 4. the fallback (see [withFallback]), used for embeds nothing claims.
///
/// ```dart
/// final registry = const TagflowRegistry(extensions: [chartsRegistry])
///     .override<HeadingBlock>((context, block) => MyHeading(block))
///     .withEmbeds({'acme.chart': (context, block) => MyChart(block)})
///     .withFallback((context, block) => const SizedBox.shrink());
/// ```
///
/// Builders render nested blocks with [TagflowBlockContext.render], which
/// goes back through the same registry, so the order holds at every depth.
@immutable
class TagflowRegistry {
  /// Creates a registry that composes [extensions] beneath its own
  /// builders.
  const TagflowRegistry({this.extensions = const []})
    : _overrides = const [],
      _embeds = const {},
      _fallback = null;

  const TagflowRegistry._({
    required this.extensions,
    required List<_Override> overrides,
    required Map<String, TagflowBlockBuilder<EmbedBlock>> embeds,
    required TagflowBlockBuilder<Block>? fallback,
  }) : _overrides = overrides,
       _embeds = embeds,
       _fallback = fallback;

  /// Registries consulted after this one's own builders, in order.
  final List<TagflowRegistry> extensions;

  final List<_Override> _overrides;
  final Map<String, TagflowBlockBuilder<EmbedBlock>> _embeds;
  final TagflowBlockBuilder<Block>? _fallback;

  /// Returns a registry that renders every block of type [B] with
  /// [builder], ahead of earlier overrides, extensions and built-ins.
  ///
  /// [B] may be a supertype, such as `ContainerBlock`, to cover several
  /// block types at once.
  TagflowRegistry override<B extends Block>(TagflowBlockBuilder<B> builder) =>
      _copy(overrides: [..._overrides, _Override<B>(builder)]);

  /// Returns a registry that renders embeds by their namespaced type id,
  /// such as `acme.chart`.
  TagflowRegistry withEmbeds(
    Map<String, TagflowBlockBuilder<EmbedBlock>> builders,
  ) => _copy(embeds: {..._embeds, ...builders});

  /// Returns a registry that renders blocks nothing else claims, which are
  /// embeds of an unknown type, with [builder].
  TagflowRegistry withFallback(TagflowBlockBuilder<Block> builder) =>
      _copy(fallback: builder);

  /// Returns a registry that adds [extension] after the existing ones.
  TagflowRegistry extend(TagflowRegistry extension) =>
      _copy(extensions: [...extensions, extension]);

  /// Builds the widget for [block], following the order above.
  Widget build(TagflowBlockContext context, Block block) =>
      _custom(context, block) ?? buildBuiltIn(context, block);

  /// Builds the fallback widget for [block].
  ///
  /// Without a fallback anywhere in the registry, an
  /// [EmbedBlock.unsupported] placeholder shows a muted label and anything
  /// else renders nothing.
  Widget buildFallback(TagflowBlockContext context, Block block) {
    final fallback = _findFallback();
    return fallback != null
        ? fallback(context, block)
        : defaultFallback(context, block);
  }

  Widget? _custom(TagflowBlockContext context, Block block) {
    if (block is EmbedBlock) {
      final embed = _embeds[block.type];
      if (embed != null) return embed(context, block);
    }
    for (final entry in _overrides.reversed) {
      if (entry.accepts(block)) return entry.build(context, block);
    }
    for (final extension in extensions) {
      final widget = extension._custom(context, block);
      if (widget != null) return widget;
    }
    return null;
  }

  TagflowBlockBuilder<Block>? _findFallback() {
    if (_fallback != null) return _fallback;
    for (final extension in extensions) {
      final fallback = extension._findFallback();
      if (fallback != null) return fallback;
    }
    return null;
  }

  TagflowRegistry _copy({
    List<TagflowRegistry>? extensions,
    List<_Override>? overrides,
    Map<String, TagflowBlockBuilder<EmbedBlock>>? embeds,
    TagflowBlockBuilder<Block>? fallback,
  }) => TagflowRegistry._(
    extensions: List.unmodifiable(extensions ?? this.extensions),
    overrides: List.unmodifiable(overrides ?? _overrides),
    embeds: Map.unmodifiable(embeds ?? _embeds),
    fallback: fallback ?? _fallback,
  );
}

final class _Override<B extends Block> {
  const _Override(this.builder);

  final TagflowBlockBuilder<B> builder;

  bool accepts(Block block) => block is B;

  Widget build(TagflowBlockContext context, Block block) =>
      builder(context, block as B);
}
