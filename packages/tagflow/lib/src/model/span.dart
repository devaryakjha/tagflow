import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

/// A formatting mark on a [Span].
///
/// Marks are a closed set so that every renderer, adapter and codec handles
/// the same vocabulary. Links are not a mark: a span carries its target in
/// [Span.link].
enum Mark {
  /// Strong importance, usually bold.
  strong,

  /// Stress emphasis, usually italic.
  emphasis,

  /// Underlined text.
  underline,

  /// Text that is no longer accurate, usually struck through.
  strikethrough,

  /// Inline code, usually monospace.
  code,

  /// Superscript, such as a footnote reference.
  superscript,

  /// Subscript, such as a chemical formula.
  subscript,
}

/// A run of text with the same marks and link.
///
/// Spans never nest. A block that holds text holds a flat list of spans, the
/// way Portable Text and ProseMirror model inline content. A line break is a
/// `\n` inside [text].
@immutable
final class Span {
  /// Creates a span of [text] with optional [marks] and [link].
  Span(this.text, {Set<Mark> marks = const {}, this.link})
    : marks = Set.unmodifiable(marks);

  /// The text this span shows.
  final String text;

  /// The marks applied to [text].
  final Set<Mark> marks;

  /// The link target, when this span is part of a link.
  final Uri? link;

  /// Whether this span has [mark].
  bool has(Mark mark) => marks.contains(mark);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Span &&
          other.text == text &&
          other.link == link &&
          const SetEquality<Mark>().equals(other.marks, marks);

  @override
  int get hashCode =>
      Object.hash(text, link, const SetEquality<Mark>().hash(marks));

  @override
  String toString() => 'Span(${[text, ...marks.map((m) => m.name)]})';
}

/// Joins the text of [spans] into one plain string.
String plainText(Iterable<Span> spans) => spans.map((s) => s.text).join();
