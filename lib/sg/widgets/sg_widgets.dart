import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_endpoints.dart';
import 'package:go_router/go_router.dart';

import '../theme/sg_theme.dart';
import '../i18n/sg_i18n.dart';

// ---------------------------------------------------------------------------
// Buttons
// ---------------------------------------------------------------------------

enum SgButtonKind { primary, teal, outline, light, navy, soft }

class SgButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final SgButtonKind kind;
  final IconData? icon;
  final bool loading;
  final bool expand;
  final double height;
  final double fontSize;

  const SgButton(
    this.label, {
    super.key,
    this.onPressed,
    this.kind = SgButtonKind.primary,
    this.icon,
    this.loading = false,
    this.expand = true,
    this.height = 54,
    this.fontSize = 16,
  });

  @override
  Widget build(BuildContext context) {
    late Color bg, fg;
    BorderSide side = BorderSide.none;
    switch (kind) {
      case SgButtonKind.primary:
        bg = SG.purple;
        fg = Colors.white;
        break;
      case SgButtonKind.teal:
        bg = SG.teal;
        fg = SG.navy;
        break;
      case SgButtonKind.outline:
        bg = Colors.white;
        fg = SG.navy;
        side = const BorderSide(color: SG.line, width: 1);
        break;
      case SgButtonKind.light:
        bg = Colors.white;
        fg = SG.navy;
        break;
      case SgButtonKind.navy:
        bg = SG.navy;
        fg = Colors.white;
        break;
      case SgButtonKind.soft:
        bg = SG.purpleSoft;
        fg = SG.purple;
        break;
    }
    final disabled = onPressed == null || loading;
    final child = loading
        ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: fg))
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 20, color: fg), const SizedBox(width: 8)],
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SG.body(fontSize, weight: FontWeight.w700, color: fg, height: 1.2)),
              ),
            ],
          );
    return Opacity(
      opacity: disabled && !loading ? .5 : 1,
      child: Material(
        color: bg,
        shape: StadiumBorder(side: side),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: disabled ? null : onPressed,
          child: Container(
            height: height,
            width: expand ? double.infinity : null,
            padding: const EdgeInsets.symmetric(horizontal: 22),
            alignment: Alignment.center,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Round 44px icon button (`.icon-btn`).
class SgIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Color bg;
  final Color fg;
  final double size;
  final String? tooltip;
  final Widget? badge;

  const SgIconButton(this.icon,
      {super.key, this.onTap, this.bg = SG.surface, this.fg = SG.navy, this.size = 44, this.tooltip, this.badge});

  /// Glass variant used over hero images.
  const SgIconButton.glass(this.icon, {super.key, this.onTap, this.tooltip, this.badge})
      : bg = const Color(0xE6FFFFFF),
        fg = SG.navy,
        size = 44;

  @override
  Widget build(BuildContext context) {
    final btn = Material(
      color: bg,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(width: size, height: size, child: Icon(icon, size: size * .45, color: fg)),
      ),
    );
    final w = badge == null
        ? btn
        : Stack(clipBehavior: Clip.none, children: [btn, PositionedDirectional(top: -2, end: -2, child: badge!)]);
    return tooltip == null ? w : Tooltip(message: tooltip!, child: w);
  }
}

/// Back button that follows RTL (chevron points right in Arabic).
class SgBackButton extends StatelessWidget {
  final bool glass;
  final VoidCallback? onTap;
  const SgBackButton({super.key, this.glass = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    void back() {
      if (onTap != null) return onTap!();
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/home');
      }
    }

    return glass
        ? SgIconButton.glass(Icons.arrow_back_ios_new_rounded, onTap: back, tooltip: tr('رجوع'))
        : SgIconButton(Icons.arrow_back_ios_new_rounded, onTap: back, tooltip: tr('رجوع'));
  }
}

// ---------------------------------------------------------------------------
// Chips, stickers, badges
// ---------------------------------------------------------------------------

class SgChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback? onTap;
  final IconData? icon;
  final double height;
  /// Active style: navy (filters) or purple-soft (selection).
  final bool softActive;

  const SgChip(this.label,
      {super.key, this.active = false, this.onTap, this.icon, this.height = 40, this.softActive = false});

  @override
  Widget build(BuildContext context) {
    final bg = active ? (softActive ? SG.purpleSoft : SG.navy) : Colors.white;
    final fg = active ? (softActive ? SG.purple : Colors.white) : SG.navy;
    final border = active ? (softActive ? SG.purple : SG.navy) : SG.line;
    return Material(
      color: bg,
      shape: StadiumBorder(side: BorderSide(color: border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 16, color: fg), const SizedBox(width: 6)],
            Text(label, style: SG.body(13, weight: FontWeight.w600, color: fg, height: 1.2)),
          ]),
        ),
      ),
    );
  }
}

/// Rotated label — "GO!", "الليلة!", "اختيار الأسبوع".
class SgSticker extends StatelessWidget {
  final String text;
  final bool purple;
  final double fontSize;
  const SgSticker(this.text, {super.key, this.purple = false, this.fontSize = 15});

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.105,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: purple ? SG.purple : Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(text, style: SG.display(fontSize, color: purple ? Colors.white : SG.purple, height: 1.3)),
      ),
    );
  }
}

/// Small pill on images (white badge / teal flag / caption).
class SgPill extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  final double fontSize;
  final IconData? icon;
  const SgPill(this.text,
      {super.key, this.bg = Colors.white, this.fg = SG.navy, this.fontSize = 12, this.icon});

  const SgPill.teal(this.text, {super.key, this.icon})
      : bg = SG.teal,
        fg = SG.navy,
        fontSize = 12;

  const SgPill.caption(this.text, {super.key, this.icon})
      : bg = const Color(0x8C0E1A44),
        fg = Colors.white,
        fontSize = 10;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: fontSize < 11 ? 9 : 11, vertical: fontSize < 11 ? 3 : 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: fontSize + 2, color: fg), const SizedBox(width: 4)],
        Text(text, style: SG.body(fontSize, weight: FontWeight.w700, color: fg, height: 1.2)),
      ]),
    );
  }
}

/// Soft colored tag (status, "إلغاء مجاني", etc.).
class SgTag extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  final IconData? icon;
  const SgTag(this.text, {super.key, this.bg = SG.tealSoft, this.fg = SG.tealDark, this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 4)],
          Text(text, style: SG.body(12, weight: FontWeight.w700, color: fg, height: 1.2)),
        ]),
      );
}

// ---------------------------------------------------------------------------
// Images
// ---------------------------------------------------------------------------

/// Network image with a gradient "mood" placeholder (and fallback when there is no URL).
class SgImage extends StatelessWidget {
  final String? url;
  final SgMood mood;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  final Widget? child;
  final bool darken;

  const SgImage({
    super.key,
    this.url,
    this.mood = SgMood.sea,
    this.width,
    this.height,
    this.borderRadius = BorderRadius.zero,
    this.child,
    this.darken = false,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = DecoratedBox(decoration: BoxDecoration(gradient: mood.gradient));
    final hasUrl = url != null && url!.trim().isNotEmpty;
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(fit: StackFit.expand, children: [
          placeholder,
          if (hasUrl)
            CachedNetworkImage(
              imageUrl: url!,
              fit: BoxFit.cover,
              fadeInDuration: const Duration(milliseconds: 220),
              placeholder: (_, __) => const SizedBox.shrink(),
              errorWidget: (_, __, ___) => const SizedBox.shrink(),
            ),
          if (darken)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x000E1A44), Color(0x140E1A44), Color(0xB30E1A44)],
                  stops: [0, .45, 1],
                ),
              ),
            ),
          if (child != null) child!,
        ]),
      ),
    );
  }
}

class SgAvatar extends StatelessWidget {
  final String? url;
  final double size;
  final SgMood mood;
  final String? initials;
  const SgAvatar({super.key, this.url, this.size = 44, this.mood = SgMood.warm, this.initials});

  @override
  Widget build(BuildContext context) => SgImage(
        url: url,
        mood: mood,
        width: size,
        height: size,
        borderRadius: BorderRadius.circular(size),
        child: (url == null || url!.isEmpty)
            ? Center(
                // No photo: initials, or a person icon (guests).
                child: initials != null && initials!.isNotEmpty
                    ? Text(initials!, style: SG.display(size * .38, color: SG.navy))
                    : Icon(Icons.person_rounded, size: size * .55, color: SG.navy.withValues(alpha: .55)),
              )
            : null,
      );
}

// ---------------------------------------------------------------------------
// Layout helpers
// ---------------------------------------------------------------------------

class SgSectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final String? subtitle;
  final EdgeInsetsGeometry padding;
  final Color color;
  const SgSectionHeader(this.title,
      {super.key,
      this.action,
      this.onAction,
      this.subtitle,
      this.padding = const EdgeInsets.symmetric(horizontal: 20),
      this.color = SG.navy});

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: SG.display(22, color: color)),
              if (subtitle != null) Text(subtitle!, style: SG.body(13, color: color == SG.navy ? SG.muted : SG.onDark)),
            ]),
          ),
          if (action != null)
            GestureDetector(
              onTap: onAction,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(action!, style: SG.body(14, weight: FontWeight.w700, color: color == SG.navy ? SG.blue : SG.teal)),
              ),
            ),
        ]),
      );
}

/// Header row used on stacked (non-tab) screens: back · title/subtitle · action.
class SgTopBar extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool showBack;
  final Color fg;
  final bool glass;
  const SgTopBar(
      {super.key, required this.title, this.subtitle, this.trailing, this.showBack = true, this.fg = SG.navy, this.glass = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: Row(children: [
          showBack ? SgBackButton(glass: glass) : const SizedBox(width: 44),
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(title, textAlign: TextAlign.center, style: SG.display(20, color: fg), maxLines: 1, overflow: TextOverflow.ellipsis),
              if (subtitle != null)
                Text(subtitle!,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SG.body(12, color: fg == SG.navy ? SG.muted : SG.onDark)),
            ]),
          ),
          trailing ?? const SizedBox(width: 44),
        ]),
      );
}

class SgCardBox extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final BorderRadius? radius;
  final bool border;
  final VoidCallback? onTap;
  const SgCardBox(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(16),
      this.color = Colors.white,
      this.radius,
      this.border = true,
      this.onTap});

  @override
  Widget build(BuildContext context) {
    final r = radius ?? BorderRadius.circular(SG.rLg);
    return Material(
      color: color,
      shape: RoundedRectangleBorder(borderRadius: r, side: border ? const BorderSide(color: SG.line) : BorderSide.none),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Fact tile (icon + label + value) on surface background.
class SgFact extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const SgFact({super.key, required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: SG.surface, borderRadius: BorderRadius.circular(SG.rMd)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: SG.purple),
          const SizedBox(height: 6),
          Text(label, style: SG.body(11, color: SG.muted, height: 1.2)),
          Text(value, maxLines: 2, overflow: TextOverflow.ellipsis, style: SG.body(14, weight: FontWeight.w700, height: 1.3)),
        ]),
      );
}

class SgFactsGrid extends StatelessWidget {
  final List<SgFact> facts;
  const SgFactsGrid(this.facts, {super.key});

  @override
  Widget build(BuildContext context) {
    if (facts.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, c) {
      final cols = facts.length >= 3 ? 3 : facts.length;
      final w = (c.maxWidth - (cols - 1) * 10) / cols;
      return Wrap(spacing: 10, runSpacing: 10, children: [for (final f in facts) SizedBox(width: w, child: f)]);
    });
  }
}

/// − n + stepper (min/max respected).
class SgStepper extends StatelessWidget {
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  const SgStepper({super.key, required this.value, required this.onChanged, this.min = 0, this.max = 99});

  @override
  Widget build(BuildContext context) {
    Widget b(IconData i, bool enabled, VoidCallback f) => Material(
          color: enabled ? Colors.white : SG.surface,
          shape: CircleBorder(side: BorderSide(color: enabled ? SG.line : SG.surface)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled ? f : null,
            child: SizedBox(width: 40, height: 40, child: Icon(i, size: 18, color: enabled ? SG.navy : SG.muted.withValues(alpha: .4))),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      b(Icons.add_rounded, value < max, () => onChanged(value + 1)),
      SizedBox(width: 36, child: Text('$value', textAlign: TextAlign.center, style: SG.display(17))),
      b(Icons.remove_rounded, value > min, () => onChanged(value - 1)),
    ]);
  }
}

/// Radio-like selectable row/card.
class SgSelectTile extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final EdgeInsetsGeometry padding;
  const SgSelectTile({super.key, required this.selected, required this.onTap, required this.child, this.padding = const EdgeInsets.all(14)});

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? SG.purpleSoft : Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SG.rMd),
            side: BorderSide(color: selected ? SG.purple : SG.line, width: selected ? 1.6 : 1)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: padding,
            child: Row(children: [
              Expanded(child: child),
              const SizedBox(width: 10),
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: selected ? SG.purple : SG.line, width: selected ? 7 : 2),
                  color: Colors.white,
                ),
              ),
            ]),
          ),
        ),
      );
}

/// Fixed bottom booking bar: summary + total + purple CTA.
class SgBottomBar extends StatelessWidget {
  final String? caption;
  final String price;
  final String? note;
  final String cta;
  final VoidCallback? onPressed;
  final bool loading;
  const SgBottomBar(
      {super.key, this.caption, required this.price, this.note, required this.cta, this.onPressed, this.loading = false});

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: SG.line)),
          boxShadow: [BoxShadow(color: Color(0x140E1A44), blurRadius: 24, offset: Offset(0, -8))],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  if (caption != null) Text(caption!, style: SG.body(12, color: SG.muted, height: 1.2)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(price, style: SG.display(22)),
                  ),
                  if (note != null) Text(note!, style: SG.body(12, weight: FontWeight.w700, color: SG.tealDark, height: 1.2)),
                ]),
              ),
              const SizedBox(width: 12),
              SizedBox(width: 170, child: SgButton(cta, onPressed: onPressed, loading: loading)),
            ]),
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// States
// ---------------------------------------------------------------------------

class SgLoading extends StatelessWidget {
  final double height;
  const SgLoading({super.key, this.height = 240});
  @override
  Widget build(BuildContext context) =>
      SizedBox(height: height, child: const Center(child: CircularProgressIndicator(color: SG.purple, strokeWidth: 2.6)));
}

class SgEmpty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? action;
  final VoidCallback? onAction;
  const SgEmpty({super.key, this.icon = Icons.travel_explore_rounded, required this.title, this.message, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(color: SG.purpleSoft, borderRadius: SG.signature(26, 50)),
            child: Icon(icon, size: 38, color: SG.purple),
          ),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: SG.display(18)),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!, textAlign: TextAlign.center, style: SG.body(14, color: SG.muted)),
          ],
          if (action != null) ...[
            const SizedBox(height: 18),
            SgButton(action!, onPressed: onAction, expand: false, height: 48, fontSize: 15),
          ],
        ]),
      );
}

class SgError extends StatelessWidget {
  final Object? error;
  final VoidCallback? onRetry;
  const SgError({super.key, this.error, this.onRetry});

  @override
  Widget build(BuildContext context) => SgEmpty(
        icon: Icons.wifi_off_rounded,
        title: tr('مش قادرين نوصل للسيرفر'),
        message: [
          error?.toString().replaceFirst('Exception: ', '') ?? tr('جرّب تاني بعد شوية.'),
          // Test builds made with SG_SITE_URL=http://127.0.0.1:8000 only work over USB with `adb reverse`.
          if (ApiEndpoints.baseUrlB.contains('127.0.0.1') || ApiEndpoints.baseUrlB.contains('localhost'))
            'Test build → ${ApiEndpoints.baseUrlB}',
        ].join('\n'),
        action: onRetry == null ? null : tr('حاول تاني'),
        onAction: onRetry,
      );
}

void sgToast(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? SG.danger : SG.navy,
    ));
}

/// Horizontal rail with consistent padding.
class SgRail extends StatelessWidget {
  final double height;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double spacing;
  const SgRail({super.key, required this.height, required this.itemCount, required this.itemBuilder, this.spacing = 14});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: itemCount,
          separatorBuilder: (_, __) => SizedBox(width: spacing),
          itemBuilder: itemBuilder,
        ),
      );
}

/// Bottom sheet scaffold with a title.
Future<T?> sgSheet<T>(BuildContext context, {required String title, required Widget Function(BuildContext) builder}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 10),
        Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: SG.line, borderRadius: BorderRadius.circular(9)))),
        Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 8), child: Text(title, style: SG.display(20))),
        Flexible(child: builder(ctx)),
      ]),
    ),
  );
}

/// Text with a check icon in front. Use it instead of the ✓ character, which
/// Arabic fonts draw like the digit «٧».
class SgCheckLine extends StatelessWidget {
  final String text;
  final Color color;
  final double size;
  final FontWeight weight;
  final IconData icon;
  final bool expand;
  const SgCheckLine(this.text,
      {super.key,
      this.color = SG.tealDark,
      this.size = 13,
      this.weight = FontWeight.w600,
      this.icon = Icons.check_circle_rounded,
      this.expand = true});

  @override
  Widget build(BuildContext context) {
    final label = Text(text, style: SG.body(size, weight: weight, color: color, height: 1.45));
    return Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: EdgeInsets.only(top: size * 0.2), child: Icon(icon, size: size + 3, color: color)),
        SizedBox(width: size * 0.4),
        expand ? Flexible(child: label) : label,
      ],
    );
  }
}
