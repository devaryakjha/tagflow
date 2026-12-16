import 'dart:ui' show lerpDouble;

// The material library is deprecated in favor of package:material_ui, but
// apps on Flutter 3.50 still put their ThemeData in it, so a theme
// extension has to live there to be found.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:tagflow/tagflow.dart' show CalloutTone;

/// The typed design tokens a `TagflowView` renders with.
///
/// Put one in [ThemeData.extensions] to style every view in an app, or pass
/// one to a single view. Without either, a view derives one from the
/// ambient [ThemeData] with [TagflowTheme.fromTheme], so light and dark
/// themes work out of the box.
@immutable
class TagflowTheme extends ThemeExtension<TagflowTheme> {
  /// Creates a theme from explicit tokens.
  ///
  /// [headingStyles] holds six styles, one per heading level from 1 to 6.
  /// [calloutColors] holds a color for every [CalloutTone].
  const TagflowTheme({
    required this.paragraphStyle,
    required this.headingStyles,
    required this.inlineCodeStyle,
    required this.codeBlockStyle,
    required this.codeBlockBackground,
    required this.quoteBorder,
    required this.calloutColors,
    required this.linkStyle,
    required this.mutedStyle,
    required this.tableBorder,
    required this.dividerColor,
    this.blockSpacing = 12,
    this.listIndent = 24,
  }) : assert(headingStyles.length == 6, 'one heading style per level');

  /// Derives a theme from the [ColorScheme] and [TextTheme] of [theme].
  factory TagflowTheme.fromTheme(ThemeData theme) {
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final dark = scheme.brightness == Brightness.dark;
    final body = (text.bodyLarge ?? const TextStyle(fontSize: 16)).copyWith(
      color: scheme.onSurface,
    );
    TextStyle heading(TextStyle? style) => (style ?? body).copyWith(
      color: scheme.onSurface,
      fontWeight: FontWeight.w600,
    );
    const mono = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: ['Menlo', 'Consolas', 'Courier New'],
    );
    return TagflowTheme(
      paragraphStyle: body,
      headingStyles: [
        heading(text.headlineMedium),
        heading(text.headlineSmall),
        heading(text.titleLarge),
        heading(text.titleMedium),
        heading(text.titleSmall),
        heading(text.labelLarge),
      ],
      inlineCodeStyle: mono.copyWith(
        fontSize: (body.fontSize ?? 16) * 0.9,
        backgroundColor: scheme.surfaceContainerHighest,
      ),
      codeBlockStyle: mono.copyWith(
        fontSize: text.bodyMedium?.fontSize ?? 14,
        height: 1.4,
        color: scheme.onSurface,
      ),
      codeBlockBackground: scheme.surfaceContainerHighest,
      quoteBorder: BorderSide(color: scheme.outlineVariant, width: 4),
      calloutColors: {
        CalloutTone.note: scheme.primary,
        CalloutTone.tip: dark
            ? const Color(0xFF7EE787)
            : const Color(0xFF1A7F37),
        CalloutTone.important: scheme.tertiary,
        CalloutTone.warning: dark
            ? const Color(0xFFE3B341)
            : const Color(0xFF9A6700),
        CalloutTone.caution: scheme.error,
      },
      linkStyle: TextStyle(
        color: scheme.primary,
        decoration: TextDecoration.underline,
        decorationColor: scheme.primary,
      ),
      mutedStyle: (text.bodySmall ?? const TextStyle(fontSize: 12)).copyWith(
        color: scheme.onSurfaceVariant,
      ),
      tableBorder: BorderSide(color: scheme.outlineVariant),
      dividerColor: scheme.outlineVariant,
    );
  }

  /// The style of paragraphs and the base style of other text.
  final TextStyle paragraphStyle;

  /// The styles of headings, indexed by level minus one.
  final List<TextStyle> headingStyles;

  /// The style merged onto spans with the code mark.
  final TextStyle inlineCodeStyle;

  /// The style of code block text.
  final TextStyle codeBlockStyle;

  /// The background color of code blocks.
  final Color codeBlockBackground;

  /// The border on the leading edge of quotes.
  final BorderSide quoteBorder;

  /// The accent color of callouts, by tone.
  final Map<CalloutTone, Color> calloutColors;

  /// The style merged onto spans with a link.
  final TextStyle linkStyle;

  /// The style of secondary text, such as placeholders and image alt text.
  final TextStyle mutedStyle;

  /// The border around and between table cells.
  final BorderSide tableBorder;

  /// The color of dividers.
  final Color dividerColor;

  /// The vertical space between sibling blocks.
  final double blockSpacing;

  /// The horizontal space list items are indented by, which holds their
  /// bullet, number or checkbox.
  final double listIndent;

  /// The style of a heading of [level], from 1 to 6.
  TextStyle headingStyle(int level) => headingStyles[(level - 1).clamp(0, 5)];

  /// The accent color of a callout of [tone].
  Color calloutColor(CalloutTone tone) =>
      calloutColors[tone] ?? linkStyle.color ?? const Color(0xFF0969DA);

  @override
  TagflowTheme copyWith({
    TextStyle? paragraphStyle,
    List<TextStyle>? headingStyles,
    TextStyle? inlineCodeStyle,
    TextStyle? codeBlockStyle,
    Color? codeBlockBackground,
    BorderSide? quoteBorder,
    Map<CalloutTone, Color>? calloutColors,
    TextStyle? linkStyle,
    TextStyle? mutedStyle,
    BorderSide? tableBorder,
    Color? dividerColor,
    double? blockSpacing,
    double? listIndent,
  }) {
    return TagflowTheme(
      paragraphStyle: paragraphStyle ?? this.paragraphStyle,
      headingStyles: headingStyles ?? this.headingStyles,
      inlineCodeStyle: inlineCodeStyle ?? this.inlineCodeStyle,
      codeBlockStyle: codeBlockStyle ?? this.codeBlockStyle,
      codeBlockBackground: codeBlockBackground ?? this.codeBlockBackground,
      quoteBorder: quoteBorder ?? this.quoteBorder,
      calloutColors: calloutColors ?? this.calloutColors,
      linkStyle: linkStyle ?? this.linkStyle,
      mutedStyle: mutedStyle ?? this.mutedStyle,
      tableBorder: tableBorder ?? this.tableBorder,
      dividerColor: dividerColor ?? this.dividerColor,
      blockSpacing: blockSpacing ?? this.blockSpacing,
      listIndent: listIndent ?? this.listIndent,
    );
  }

  @override
  TagflowTheme lerp(TagflowTheme? other, double t) {
    if (other == null) return this;
    TextStyle style(TextStyle a, TextStyle b) => TextStyle.lerp(a, b, t)!;
    return TagflowTheme(
      paragraphStyle: style(paragraphStyle, other.paragraphStyle),
      headingStyles: [
        for (var i = 0; i < 6; i++)
          style(headingStyles[i], other.headingStyles[i]),
      ],
      inlineCodeStyle: style(inlineCodeStyle, other.inlineCodeStyle),
      codeBlockStyle: style(codeBlockStyle, other.codeBlockStyle),
      codeBlockBackground: Color.lerp(
        codeBlockBackground,
        other.codeBlockBackground,
        t,
      )!,
      quoteBorder: BorderSide.lerp(quoteBorder, other.quoteBorder, t),
      calloutColors: {
        for (final tone in CalloutTone.values)
          tone: Color.lerp(calloutColor(tone), other.calloutColor(tone), t)!,
      },
      linkStyle: style(linkStyle, other.linkStyle),
      mutedStyle: style(mutedStyle, other.mutedStyle),
      tableBorder: BorderSide.lerp(tableBorder, other.tableBorder, t),
      dividerColor: Color.lerp(dividerColor, other.dividerColor, t)!,
      blockSpacing: lerpDouble(blockSpacing, other.blockSpacing, t)!,
      listIndent: lerpDouble(listIndent, other.listIndent, t)!,
    );
  }
}
