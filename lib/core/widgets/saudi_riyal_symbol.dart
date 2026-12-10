import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Official Saudi Central Bank (SAMA) Saudi Riyal SVG vector symbol.
class SaudiRiyalSymbol extends StatelessWidget {
  static const String assetPath = 'assets/icons/saudi_riyal.svg';
  static const double _aspectRatio = 1124.14 / 1256.39;

  final double? size;
  final Color? color;
  final bool strikethrough;

  const SaudiRiyalSymbol({
    super.key,
    this.size,
    this.color,
    this.strikethrough = false,
  });

  /// Preloads the SVG asset into [svg.cache] so it renders on frame 1.
  static Future<void> preload() async {
    const loader = SvgAssetLoader(assetPath);
    await svg.cache.putIfAbsent(
      loader.cacheKey(null),
      () => loader.loadBytes(null),
    );
  }

  @override
  Widget build(BuildContext context) {
    final defaultStyle = DefaultTextStyle.of(context).style;
    final effectiveHeight = size ?? ((defaultStyle.fontSize ?? 14.0) * 0.92);
    final effectiveWidth = effectiveHeight * _aspectRatio;
    final effectiveColor = color ?? defaultStyle.color ?? Colors.black;

    Widget icon = SvgPicture.asset(
      assetPath,
      width: effectiveWidth,
      height: effectiveHeight,
      fit: BoxFit.contain,
      colorFilter: ColorFilter.mode(effectiveColor, BlendMode.srcIn),
    );

    if (strikethrough) {
      icon = Stack(
        alignment: Alignment.center,
        children: [
          icon,
          Container(
            width: effectiveWidth + 2,
            height: 1.2,
            color: effectiveColor,
          ),
        ],
      );
    }

    return SizedBox(
      width: effectiveWidth,
      height: effectiveHeight,
      child: icon,
    );
  }
}

/// Drop-in replacement for [Text] that replaces written Saudi Riyal currency
/// tokens (`﷼`, `ر.س`, `ريال`, `SAR`, `sar`) inline with [SaudiRiyalSymbol].
class CurrencyText extends StatelessWidget {
  static final RegExp _currencyPattern = RegExp(
    r'﷼|ر\.س\.?|ريال|\bSAR\b|\bsar\b',
  );

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextDirection? textDirection;
  final bool? softWrap;

  const CurrencyText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.textDirection,
    this.softWrap,
  });

  /// Returns true if [text] contains any currency token handled by [CurrencyText].
  static bool hasCurrency(String text) => _currencyPattern.hasMatch(text);

  @override
  Widget build(BuildContext context) {
    final matches = _currencyPattern.allMatches(data).toList();
    if (matches.isEmpty) {
      return Text(
        data,
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
        textDirection: textDirection,
        softWrap: softWrap,
      );
    }

    final defaultStyle = DefaultTextStyle.of(context).style;
    final effectiveStyle =
        style != null ? defaultStyle.merge(style) : defaultStyle;
    final fontSize = effectiveStyle.fontSize ?? 14.0;
    final symbolSize = fontSize * 0.88;
    final symbolColor = effectiveStyle.color ?? Colors.black;
    final isStrikethrough =
        effectiveStyle.decoration == TextDecoration.lineThrough;

    final spans = <InlineSpan>[];
    int lastEnd = 0;

    for (final match in matches) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: data.substring(lastEnd, match.start)));
      }

      final needsLeadingGap =
          match.start > 0 && !RegExp(r'\s').hasMatch(data[match.start - 1]);
      final needsTrailingGap =
          match.end < data.length && !RegExp(r'\s').hasMatch(data[match.end]);

      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: EdgeInsets.only(
              left: needsLeadingGap ? 3 : 0,
              right: needsTrailingGap ? 3 : 0,
            ),
            child: SaudiRiyalSymbol(
              size: symbolSize,
              color: symbolColor,
              strikethrough: isStrikethrough,
            ),
          ),
        ),
      );
      lastEnd = match.end;
    }

    if (lastEnd < data.length) {
      spans.add(TextSpan(text: data.substring(lastEnd)));
    }

    return Text.rich(
      TextSpan(style: style, children: spans),
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
      textDirection: textDirection,
      softWrap: softWrap,
    );
  }
}
