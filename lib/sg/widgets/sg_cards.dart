import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/sg_api.dart';
import '../data/sg_models.dart';
import '../theme/sg_theme.dart';
import 'sg_widgets.dart';
import '../i18n/sg_i18n.dart';

/// Route to an item's detail screen.
String sgItemPath(String type, int id) => '/s/$type/$id';
void sgOpenItem(BuildContext context, SgItem item) => context.push(sgItemPath(item.type, item.id));

/// Unit shown after the price ("للفرد", "الليلة"…).
String sgUnit(String type, {Map<String, dynamic>? raw}) {
  switch (type) {
    case 'tour':
      return tr('للفرد');
    case 'hotel':
    case 'space':
      return tr('الليلة');
    case 'boat':
      return tr('الساعة');
    case 'car':
      return tr('الرحلة');
    case 'event':
    case 'museum':
      return tr('التذكرة');
    case 'flight':
      return tr('للراكب');
    default:
      return '';
  }
}

/// One-line meta for a card, built from the type-specific search fields.
String sgItemMeta(SgItem i) {
  final r = i.raw;
  final parts = <String>[];
  switch (i.type) {
    case 'tour':
      if (sgStr(r['duration']) != null) parts.add(sgStr(r['duration'])!);
      break;
    case 'space':
      if (sgInt(r['bed']) > 0) parts.add(trf('{0} سرير', [sgInt(r['bed'])]));
      if (sgInt(r['max_guests']) > 0) parts.add(trf('حتى {0} أفراد', [sgInt(r['max_guests'])]));
      if (sgInt(r['square']) > 0) parts.add(trf('{0}م²', [sgInt(r['square'])]));
      break;
    case 'boat':
      if (sgInt(r['max_guest']) > 0) parts.add(trf('حتى {0} فرد', [sgInt(r['max_guest'])]));
      if (sgStr(r['length']) != null) parts.add(sgStr(r['length'])!);
      if (sgInt(r['cabin']) > 0) parts.add(trf('{0} كابينة', [sgInt(r['cabin'])]));
      break;
    case 'car':
      if (sgInt(r['passenger']) > 0) parts.add(trf('{0} ركاب', [sgInt(r['passenger'])]));
      if (sgInt(r['baggage']) > 0) parts.add(trf('{0} شنط', [sgInt(r['baggage'])]));
      if (sgStr(r['gear']) != null) parts.add(sgStr(r['gear']) == 'Auto' ? tr('أوتوماتيك') : tr('مانيوال'));
      break;
    case 'event':
    case 'museum':
      if (sgStr(r['start_time']) != null) parts.add(sgStr(r['start_time'])!);
      if (sgStr(r['duration']) != null) parts.add(sgStr(r['duration'])!);
      break;
  }
  if (i.locationName != null) parts.add(i.locationName!);
  return parts.join(' · ');
}

/// Heart that toggles the wishlist on the server (asks to log in when signed out).
class SgWishButton extends ConsumerStatefulWidget {
  final SgItem? item;
  final String? type;
  final int? id;
  final bool initial;
  final double size;
  const SgWishButton({super.key, this.item, this.type, this.id, this.initial = false, this.size = 40});

  @override
  ConsumerState<SgWishButton> createState() => _SgWishButtonState();
}

class _SgWishButtonState extends ConsumerState<SgWishButton> {
  late bool on = widget.item?.wishlisted ?? widget.initial;
  bool busy = false;

  Future<void> _toggle() async {
    if (!ref.read(sgIsAuthed)) {
      sgToast(context, tr('سجّل دخولك عشان تحفظ في المفضلة'));
      context.push('/login');
      return;
    }
    final type = widget.item?.type ?? widget.type!;
    final id = widget.item?.id ?? widget.id!;
    setState(() {
      on = !on;
      busy = true;
    });
    try {
      await ref.read(sgApiProvider).setWishlist(type, id, on);
      widget.item?.wishlisted = on;
      ref.invalidate(sgWishlistProvider);
    } catch (e) {
      if (mounted) {
        setState(() => on = !on);
        sgToast(context, e.toString(), error: true);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xEBFFFFFF),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: busy ? null : _toggle,
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: Icon(on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: widget.size * .5, color: on ? SG.purple : SG.navy),
          ),
        ),
      );
}

class _PriceLine extends StatelessWidget {
  final SgItem item;
  final double size;
  const _PriceLine(this.item, {this.size = 18});

  @override
  Widget build(BuildContext context) {
    final unit = sgUnit(item.type);
    final p = item.finalPrice;
    return Text.rich(
      TextSpan(style: SG.body(12, color: SG.muted), children: [
        if (p != null && p > 0) TextSpan(text: tr('من ')),
        TextSpan(text: sgMoney(p), style: SG.display(size, color: SG.navy)),
        if (item.hasDiscount)
          TextSpan(
              text: '  ${sgMoney(item.price)}',
              style: SG.body(12, color: SG.muted).copyWith(decoration: TextDecoration.lineThrough)),
        if (unit.isNotEmpty && p != null && p > 0) TextSpan(text: ' $unit'),
      ]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _Rating extends StatelessWidget {
  final SgItem item;
  const _Rating(this.item);
  @override
  Widget build(BuildContext context) {
    if (item.reviewCount == 0) return Text(tr('جديد'), style: SG.body(13, weight: FontWeight.w700, color: SG.tealDark));
    return Text.rich(TextSpan(style: SG.body(13, weight: FontWeight.w700), children: [
      TextSpan(text: '★ ${item.reviewScore.toStringAsFixed(1)}'),
      TextSpan(text: ' (${item.reviewCount})', style: SG.body(13, color: SG.muted)),
    ]));
  }
}

/// Full-width list card (AppTours "كل التجارب").
class SgListCard extends StatelessWidget {
  final SgItem item;
  final int index;
  final String? badge;
  final String? flag;
  final double imageHeight;
  final Widget? extra;
  /// Replaces the default "من $X / unit" price block (hotels show per-night + total).
  final Widget? price;
  const SgListCard(
      {super.key, required this.item, this.index = 0, this.badge, this.flag, this.imageHeight = 210, this.extra, this.price});

  @override
  Widget build(BuildContext context) {
    final meta = sgItemMeta(item);
    return GestureDetector(
      onTap: () => sgOpenItem(context, item),
      behavior: HitTestBehavior.opaque,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SgImage(
          url: item.image,
          mood: SgMoodGradient.forType(item.type, index),
          height: imageHeight,
          width: double.infinity,
          borderRadius: BorderRadius.circular(26),
          child: Stack(children: [
            PositionedDirectional(
              top: 14,
              start: 14,
              child: Wrap(spacing: 6, children: [
                if (badge != null) SgPill(badge!),
                if (item.discountPercent != null && item.discountPercent! > 0) SgPill(trf('خصم {0}%', [item.discountPercent]), bg: SG.purple, fg: Colors.white),
                if (flag != null) SgPill.teal(flag!),
              ]),
            ),
            PositionedDirectional(top: 12, end: 12, child: SgWishButton(item: item)),
          ]),
        ),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: SG.display(17, weight: FontWeight.w800)),
              if (meta.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(13, color: SG.muted)),
                ),
              const SizedBox(height: 4),
              _Rating(item),
            ]),
          ),
          const SizedBox(width: 10),
          Padding(padding: const EdgeInsets.only(top: 2), child: price ?? _PriceLine(item)),
        ]),
        if (extra != null) ...[const SizedBox(height: 10), extra!],
      ]),
    );
  }
}

/// 250px rail card (Home "متاح بكرة").
class SgRailCard extends StatelessWidget {
  final SgItem item;
  final int index;
  final String? badge;
  final double width;
  const SgRailCard({super.key, required this.item, this.index = 0, this.badge, this.width = 250});

  @override
  Widget build(BuildContext context) {
    final meta = sgItemMeta(item);
    return SizedBox(
      width: width,
      child: GestureDetector(
        onTap: () => sgOpenItem(context, item),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SgImage(
            url: item.image,
            mood: SgMoodGradient.forType(item.type, index),
            height: 190,
            width: width,
            borderRadius: BorderRadius.circular(26),
            child: Stack(children: [
              if (badge != null) PositionedDirectional(top: 12, start: 12, child: SgPill(badge!)),
              PositionedDirectional(top: 10, end: 10, child: SgWishButton(item: item, size: 36)),
            ]),
          ),
          const SizedBox(height: 10),
          Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.display(17, weight: FontWeight.w800)),
          const SizedBox(height: 2),
          Row(children: [
            Expanded(child: Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(13, color: SG.muted))),
            _PriceLine(item, size: 16),
          ]),
        ]),
      ),
    );
  }
}

/// Car card for rails. Car photos are cut-outs on white, so the car sits on
/// a tinted stage (like the service tiles) instead of a full-bleed photo.
class SgCarCard extends StatelessWidget {
  final SgItem item;
  final int index;
  final double width;
  const SgCarCard({super.key, required this.item, this.index = 0, this.width = 250});

  @override
  Widget build(BuildContext context) {
    final r = item.raw;
    const stages = [(SG.purpleSoft, SG.purple), (SG.blueSoft, SG.blue), (SG.tealSoft, SG.tealDark)];
    final stage = stages[index % stages.length];
    final specs = <(IconData, String)>[
      if (sgInt(r['passenger']) > 0) (Icons.person_rounded, '${sgInt(r['passenger'])}'),
      if (sgInt(r['baggage']) > 0) (Icons.luggage_rounded, '${sgInt(r['baggage'])}'),
      if (sgStr(r['gear']) != null) (Icons.settings_rounded, sgStr(r['gear']) == 'Auto' ? tr('أوتوماتيك') : tr('مانيوال')),
    ];
    return SizedBox(
      width: width,
      child: GestureDetector(
        onTap: () => sgOpenItem(context, item),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            height: 160,
            width: width,
            decoration: BoxDecoration(color: stage.$1, borderRadius: index.isEven ? SG.signature(26, 80) : BorderRadius.circular(26)),
            child: Stack(children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 30, 16, 12),
                  child: item.image == null
                      ? Icon(Icons.directions_car_filled_rounded, size: 64, color: stage.$2)
                      : CachedNetworkImage(
                          imageUrl: item.image!,
                          fit: BoxFit.contain,
                          // White photo backgrounds blend into the tint.
                          color: stage.$1,
                          colorBlendMode: BlendMode.multiply,
                          errorWidget: (_, __, ___) => Icon(Icons.directions_car_filled_rounded, size: 64, color: stage.$2),
                        ),
                ),
              ),
              PositionedDirectional(top: 10, end: 10, child: SgWishButton(item: item, size: 36)),
            ]),
          ),
          const SizedBox(height: 10),
          Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.display(17, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          Row(children: [
            for (final sp in specs) ...[
              Icon(sp.$1, size: 15, color: SG.muted),
              const SizedBox(width: 3),
              Text(sp.$2, style: SG.body(12, color: SG.muted, height: 1.2)),
              const SizedBox(width: 10),
            ],
            const Spacer(),
            _PriceLine(item, size: 16),
          ]),
        ]),
      ),
    );
  }
}

/// Featured hero card with sticker + one big corner (AppTours "اختيار الأسبوع").
class SgFeatureCard extends StatelessWidget {
  final SgItem item;
  final String sticker;
  final double height;
  final SgMood? mood;
  final String? subtitle;
  final String? cta;
  const SgFeatureCard(
      {super.key, required this.item, this.sticker = 'اختيار الأسبوع', this.height = 260, this.mood, this.subtitle, this.cta});

  @override
  Widget build(BuildContext context) {
    final p = item.finalPrice;
    return GestureDetector(
      onTap: () => sgOpenItem(context, item),
      child: SgImage(
        url: item.image,
        mood: mood ?? SgMoodGradient.forType(item.type, 1),
        height: height,
        width: double.infinity,
        darken: true,
        borderRadius: SG.signature(28, 110),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SgSticker(tr(sticker), fontSize: 14),
            const Spacer(),
            Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: SG.display(22, color: Colors.white)),
            const SizedBox(height: 6),
            Padding(
              // the signature corner (bottom-left, r=110) eats ~30px at this height
              padding: const EdgeInsets.only(left: 26),
              child: Row(children: [
              Expanded(
                child: Text(subtitle ?? sgItemMeta(item),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(13, color: const Color(0xFFFFF1E4))),
              ),
              if (cta != null)
                SgPill(cta!, bg: SG.teal, fg: SG.navy, fontSize: 14)
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                  child: Text.rich(TextSpan(style: SG.body(12), children: [
                    if (p != null && p > 0) TextSpan(text: tr('من ')),
                    TextSpan(text: sgMoney(p), style: SG.display(15)),
                  ])),
                ),
            ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Compact horizontal row (image left, info right) — used in favorites / cart suggestions.
class SgRowCard extends StatelessWidget {
  final SgItem item;
  final int index;
  final Widget? trailing;
  final String? subtitle;
  const SgRowCard({super.key, required this.item, this.index = 0, this.trailing, this.subtitle});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => sgOpenItem(context, item),
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            SgImage(
                url: item.image,
                mood: SgMoodGradient.forType(item.type, index),
                width: 92,
                height: 92,
                borderRadius: BorderRadius.circular(22)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(sgTypeSingular[item.type] ?? '', style: SG.body(12, weight: FontWeight.w700, color: SG.purple)),
                Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: SG.display(15, weight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(subtitle ?? sgItemMeta(item), maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(12, color: SG.muted)),
                const SizedBox(height: 2),
                _PriceLine(item, size: 15),
              ]),
            ),
            if (trailing != null) trailing!,
          ]),
        ),
      );
}

/// Shimmer-free skeleton list used while loading lists.
class SgListSkeleton extends StatelessWidget {
  final int count;
  final double height;
  const SgListSkeleton({super.key, this.count = 3, this.height = 210});
  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < count; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(height: height, decoration: BoxDecoration(color: SG.surface, borderRadius: BorderRadius.circular(26))),
              const SizedBox(height: 12),
              Container(height: 16, width: 200, decoration: BoxDecoration(color: SG.surface, borderRadius: BorderRadius.circular(8))),
              const SizedBox(height: 8),
              Container(height: 12, width: 140, decoration: BoxDecoration(color: SG.surface, borderRadius: BorderRadius.circular(8))),
            ]),
          ),
      ]);
}
