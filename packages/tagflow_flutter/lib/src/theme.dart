import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';
import 'package:tagflow/tagflow.dart' show CalloutTone;

/// The typed design tokens a `TagflowView` renders with.
///
/// Pass one to a view, or put one above many views with a
/// [TagflowThemeScope]. Without either, a view uses
/// [TagflowTheme.fallback] for the platform's brightness and the ambient
/// [DefaultTextStyle]. tagflow_flutter depends on no design system: an app
/// maps its own tokens (Material, Cupertino or its own) onto this class.
@immutable
class TagflowTheme {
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

  /// A plain, readable theme for [brightness], built on [base].
  ///
  /// The colors follow GitHub's Markdown palette, so documents read well
  /// before an app styles them.
  factory TagflowTheme.fallback({
    Brightness brightness = Brightness.light,
    TextStyle base = const TextStyle(fontSize: 16, height: 1.5),
  }) {
    final dark = brightness == Brightness.dark;
    final ink = dark ? const Color(0xFFE6EDF3) : const Color(0xFF1F2328);
    final muted = dark ? const Color(0xFF9198A1) : const Color(0xFF59636E);
    final line = dark ? const Color(0xFF3D444D) : const Color(0xFFD1D9E0);
    final wash = dark ? const Color(0xFF262C36) : const Color(0xFFEFF2F5);
    final accent = dark ? const Color(0xFF4493F8) : const Color(0xFF0969DA);
    final size = base.fontSize ?? 16;
    final body = base.copyWith(color: ink, fontSize: size);
    TextStyle heading(double scale) => body.copyWith(
      fontSize: size * scale,
      height: 1.25,
      fontWeight: FontWeight.w600,
    );
    const mono = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: ['Menlo', 'Consolas', 'Courier New'],
    );
    return TagflowTheme(
      paragraphStyle: body,
      headingStyles: [
        heading(1.75),
        heading(1.5),
        heading(1.25),
        heading(1.125),
        heading(1),
        heading(0.875),
      ],
      inlineCodeStyle: mono.copyWith(
        fontSize: size * 0.9,
        backgroundColor: wash,
      ),
      codeBlockStyle: mono.copyWith(
        fontSize: size * 0.875,
        height: 1.4,
        color: ink,
      ),
      codeBlockBackground: wash,
      quoteBorder: BorderSide(color: line, width: 4),
      calloutColors: {
        CalloutTone.note: accent,
        CalloutTone.tip: dark
            ? const Color(0xFF7EE787)
            : const Color(0xFF1A7F37),
        CalloutTone.important: dark
            ? const Color(0xFFAB7DF8)
            : const Color(0xFF8250DF),
        CalloutTone.warning: dark
            ? const Color(0xFFE3B341)
            : const Color(0xFF9A6700),
        CalloutTone.caution: dark
            ? const Color(0xFFF85149)
            : const Color(0xFFD1242F),
      },
      linkStyle: TextStyle(
        color: accent,
        decoration: TextDecoration.underline,
        decorationColor: accent,
      ),
      mutedStyle: body.copyWith(fontSize: size * 0.75, color: muted),
      tableBorder: BorderSide(color: line),
      dividerColor: line,
    );
  }

  /// The theme for views below [context]: the nearest
  /// [TagflowThemeScope], or [TagflowTheme.fallback] for the platform's
  /// brightness and the ambient [DefaultTextStyle].
  factory TagflowTheme.of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<TagflowThemeScope>();
    if (scope != null) return scope.theme;
    return TagflowTheme.fallback(
      brightness:
          MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.light,
      base: const TextStyle(
        fontSize: 16,
        height: 1.5,
      ).merge(DefaultTextStyle.of(context).style),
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

  /// A copy with the given tokens replaced.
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

  /// The theme [t] of the way from this to [other], for animating
  /// between themes.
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

/// Makes [theme] the [TagflowTheme] of every view below it.
class TagflowThemeScope extends InheritedWidget {
  /// Provides [theme] to [child].
  const TagflowThemeScope({
    required this.theme,
    required super.child,
    super.key,
  });

  /// The theme views below use.
  final TagflowTheme theme;

  @override
  bool updateShouldNotify(TagflowThemeScope oldWidget) =>
      theme != oldWidget.theme;
}
