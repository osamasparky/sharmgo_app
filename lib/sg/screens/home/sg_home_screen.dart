import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../features/auth/auth_provider.dart';
import '../../data/sg_api.dart';
import '../../data/sg_app_layout.dart';
import '../../data/sg_guest_cart.dart';
import '../../data/sg_models.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_cards.dart';
import '../../widgets/sg_widgets.dart';
import '../../i18n/sg_i18n.dart';
import '../../widgets/sg_ads.dart';
import '../services/sg_shop_screens.dart';

class _Service {
  final String type, label, route;
  final IconData icon;
  final Color bg, fg;
  const _Service(this.type, this.label, this.route, this.icon, this.bg, this.fg);
}

List<_Service> get _services => [
  _Service('tour', tr('رحلات'), '/tours', Icons.sailing_rounded, SG.tealSoft, SG.tealDark),
  _Service('hotel', tr('فنادق'), '/hotels', Icons.hotel_rounded, SG.purpleSoft, SG.purple),
  _Service('space', tr('شقق فندقية'), '/apartments', Icons.apartment_rounded, SG.blueSoft, SG.blue),
  _Service('boat', tr('مراكب'), '/boats', Icons.directions_boat_filled_rounded, SG.tealSoft, SG.tealDark),
  _Service('flight', tr('طيران'), '/flights', Icons.flight_takeoff_rounded, SG.blueSoft, SG.blue),
  _Service('car', tr('سيارات'), '/cars', Icons.directions_car_filled_rounded, SG.purpleSoft, SG.purple),
  _Service('event', tr('فعاليات'), '/events', Icons.local_activity_rounded, SG.purpleSoft, SG.purple),
  _Service('guide', tr('مرشدين'), '/guides', Icons.record_voice_over_rounded, SG.tealSoft, SG.tealDark),
];

// Shown as chips under the grid; they move up into the grid when a service
// above is turned off, so the grid stays full.
List<_Service> get _chips => [
  _Service('visa', tr('التأشيرات'), '/visa', Icons.badge_rounded, SG.blueSoft, SG.blue),
  _Service('museum', tr('المتاحف والمعالم'), '/museums', Icons.account_balance_rounded, SG.purpleSoft, SG.purple),
  _Service('product', tr('متجر الهدايا'), '/store', Icons.shopping_bag_rounded, SG.tealSoft, SG.tealDark),
];

/// AppHome. The sections and their order come from the dashboard
/// (Mobile App › App home builder); see [sgHomeLayoutProvider].
class SgHomeScreen extends ConsumerWidget {
  const SgHomeScreen({super.key});

  static Widget? _section(SgSection s) => switch (s.type) {
        'hero' => _Hero(s),
        'services' => _ServicesGrid(s),
        'shop_promo' => _ShopPromo(s),
        'moods' => _Moods(s),
        'listing' => _Listing(s),
        'cart_promo' => _CartPromo(s),
        'spotlight' => _Spotlight(s),
        'guides' => _Guides(s),
        'stays' => _Stays(s),
        'banner' => _Banner(s),
        'stores' => _Stores(s),
        _ => null, // a type this app version doesn't know yet
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top = MediaQuery.of(context).padding.top;
    final layout = ref.watch(sgHomeLayoutProvider);
    final sections = layout.valueOrNull ?? (layout.isLoading ? const <SgSection>[] : sgDefaultSections);
    final blocks = [for (final s in sections) _section(s)].whereType<Widget>().toList();
    return RefreshIndicator(
      color: SG.purple,
      onRefresh: () async {
        ref.invalidate(sgSearchProvider);
        ref.invalidate(sgCartProvider);
        ref.invalidate(sgGuidesProvider);
        ref.invalidate(sgStoresProvider);
        ref.invalidate(sgHomeLayoutProvider);
        await ref.read(sgHomeLayoutProvider.future);
      },
      child: ListView(padding: EdgeInsets.only(top: top + 12, bottom: 32), children: [
        const _Header(),
        const SizedBox(height: 18),
        if (layout.isLoading && !layout.hasValue) const SgLoading(height: 300),
        for (var i = 0; i < blocks.length; i++) ...[
          if (i > 0) const SizedBox(height: 28),
          blocks[i],
        ],
      ]),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final cartCount = ref.watch(sgCartBadgeProvider);
    final h = DateTime.now().hour;
    final greet = h < 12 ? tr('صباح الخير') : tr('مساء الخير');
    final name = auth.isAuthenticated ? (auth.user?.firstName ?? auth.user?.displayName ?? '') : '';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(children: [
        GestureDetector(
          onTap: () => context.go('/profile'),
          child: SgAvatar(url: auth.user?.avatarUrl, size: 44, initials: name.isNotEmpty ? name.characters.first : null),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name.isEmpty ? '$greet 👋' : trf('{0}، {1}', [greet, name]), maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(13, color: SG.muted, height: 1.2)),
            InkWell(
              onTap: () => context.go('/discover'),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.place_rounded, size: 16, color: SG.purple),
                const SizedBox(width: 2),
                Text(tr('شرم الشيخ'), style: SG.body(16, weight: FontWeight.w800, height: 1.3)),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
              ]),
            ),
          ]),
        ),
        SgIconButton(
          Icons.shopping_bag_outlined,
          tooltip: tr('سلة الرحلة'),
          onTap: () => context.go('/cart'),
          badge: cartCount == 0
              ? null
              : Container(
                  constraints: const BoxConstraints(minWidth: 20),
                  height: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: SG.purple, borderRadius: BorderRadius.circular(999), border: Border.all(color: Colors.white, width: 2)),
                  child: Text('$cartCount', style: SG.body(10, weight: FontWeight.w700, color: Colors.white, height: 1)),
                ),
        ),
        const SizedBox(width: 8),
        SgIconButton(Icons.notifications_none_rounded, tooltip: tr('الإشعارات'), onTap: () => context.push('/notifications')),
      ]),
    );
  }
}

class _Hero extends StatelessWidget {
  final SgSection s;
  const _Hero(this.s);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('شرم كلها\nفي حجز واحد.'), style: SG.display(30, height: 1.25)),
          const SizedBox(height: 16),
          Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: SG.line)),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => context.push('/search'),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: SG.purple, borderRadius: BorderRadius.circular(16)),
                    child: const Icon(Icons.search_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.subtitle ?? tr('رايح فين النهارده؟'), style: SG.body(16, weight: FontWeight.w700, height: 1.3)),
                      Text(tr('رحلة، فندق، مركب، فعالية…'), style: SG.body(13, color: SG.muted, height: 1.3)),
                    ]),
                  ),
                  const Icon(Icons.tune_rounded, color: SG.muted),
                  const SizedBox(width: 4),
                ]),
              ),
            ),
          ),
        ]),
      );
}

class _ServicesGrid extends ConsumerWidget {
  final SgSection s;
  const _ServicesGrid(this.s);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final modules = ref.watch(sgModulesProvider).valueOrNull ?? sgTypeNames.keys.toSet();
    // The dashboard can pick which services show; none picked = all.
    bool pick(_Service x) => modules.contains(x.type) && (s.services.isEmpty || s.services.contains(x.type));
    final all = [..._services.where(pick), ..._chips.where(pick)];
    // Up to two full rows of 4 in the grid; the rest as chips.
    final tiles = all.take(8).toList();
    final chips = all.skip(8).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(children: [
        GridView(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 14, mainAxisExtent: 108),
          // Without this the grid adds the status-bar height above itself.
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final t in tiles)
              InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => context.push(t.route),
                child: Column(children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(22)),
                    child: Icon(t.icon, size: 28, color: t.fg),
                  ),
                  const SizedBox(height: 6),
                  Text(t.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(12, weight: FontWeight.w700, height: 1.2)),
                ]),
              ),
          ],
        ),
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(children: [
              for (final c in chips)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: SgChip(c.label, icon: c.icon, onTap: () => context.push(c.route), height: 40),
                ),
            ]),
          ),
        ],
      ]),
    );
  }
}

class _Moods extends ConsumerWidget {
  final SgSection s;
  const _Moods(this.s);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String count(SgQuery q) {
      final v = ref.watch(sgSearchProvider(q)).valueOrNull;
      return v == null ? '…' : '${v.total}';
    }

    final moods = [
      (SgMood.sea, tr('البحر'), tr('رحلات بحرية · غطس · يخوت'), const SgQuery('tour', {'cat_id[]': 9}, 1), '/tours?cat=9', SG.signature(28, 110), tr('سنوركل')),
      (SgMood.desert, tr('الصحرا'), tr('سفاري · سانت كاترين · معالم'), const SgQuery('tour', {'cat_id[]': 11}, 1), '/tours?cat=11', BorderRadius.circular(28), tr('الغروب')),
      (
        SgMood.night,
        tr('الليل'),
        tr('فعاليات · سهرات · عشا'),
        const SgQuery('event', {}, 1),
        '/events',
        const BorderRadius.only(
            topLeft: Radius.circular(28), topRight: Radius.circular(110), bottomLeft: Radius.circular(28), bottomRight: Radius.circular(28)),
        tr('خليج نعمة')
      ),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SgSectionHeader(s.title('النهارده مزاجك إيه؟')),
      const SizedBox(height: 14),
      SgRail(
        height: 290,
        itemCount: moods.length,
        itemBuilder: (_, i) {
          final m = moods[i];
          final first = ref.watch(sgSearchProvider(m.$4)).valueOrNull?.items.firstOrNull;
          // Card 0 has its big curve bottom-left, card 2 top-right: keep pills away from them.
          final topAlign = i == 2 ? Alignment.centerLeft : AlignmentDirectional.centerStart;
          final bottomAlign = i == 0 ? Alignment.centerRight : AlignmentDirectional.centerStart;
          return GestureDetector(
            onTap: () => context.push(m.$5),
            child: SgImage(
              url: first?.image,
              mood: m.$1,
              width: 236,
              height: 290,
              borderRadius: m.$6,
              darken: true,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Align(alignment: topAlign, child: SgPill.caption(first?.locationName ?? m.$7)),
                  const Spacer(),
                  Text(m.$2, style: SG.display(30, color: Colors.white, height: 1.1)),
                  const SizedBox(height: 4),
                  Text(m.$3, style: SG.body(13, color: Colors.white)),
                  const SizedBox(height: 10),
                  Align(alignment: bottomAlign, child: SgPill(trf('{0} تجربة ←', [count(m.$4)]))),
                ]),
              ),
            ),
          );
        },
      ),
    ]);
  }
}

const _listRoutes = {
  'tour': '/tours',
  'hotel': '/hotels',
  'space': '/apartments',
  'boat': '/boats',
  'car': '/cars',
  'event': '/events',
  'museum': '/museums',
  'product': '/store',
};

/// Cards of one service (hotels, cars, tours…), as a rail, big cards or a grid.
class _Listing extends ConsumerWidget {
  final SgSection s;
  const _Listing(this.s);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = s.service ?? 'tour';
    final route = _listRoutes[type];
    final res = ref.watch(sgSearchProvider(SgQuery(type, const {}, s.featured ? 30 : s.limit)));
    final style = s.style ?? 'rail';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SgSectionHeader(
        s.title(sgTypeNames[type] ?? ''),
        subtitle: s.subtitle,
        action: route == null ? null : tr('الكل'),
        onAction: route == null ? null : () => context.push(route),
      ),
      const SizedBox(height: 14),
      res.when(
        loading: () => SgLoading(height: style == 'rail' ? 260 : 320),
        error: (e, _) => SgError(error: e, onRetry: () => ref.invalidate(sgSearchProvider)),
        data: (p) {
          var items = [...p.items]..sort((a, b) => (b.featured ? 1 : 0) - (a.featured ? 1 : 0));
          if (s.featured) items = items.where((e) => e.featured).toList();
          items = items.take(s.limit).toList();
          if (items.isEmpty) return SgEmpty(title: tr('مفيش حاجة متاحة دلوقتي'));
          if (type == 'product') {
            return style == 'grid'
                ? _Grid(items: items, extent: 262, builder: (it, i) => SgProductCard(it, index: i))
                : SgRail(height: 262, spacing: 12, itemCount: items.length,
                    itemBuilder: (_, i) => SizedBox(width: 168, child: SgProductCard(items[i], index: i)));
          }
          if (type == 'car') {
            return style == 'grid'
                ? _Grid(items: items, extent: 232, builder: (it, i) => SgCarCard(item: it, index: i, width: double.infinity))
                : SgRail(height: 232, itemCount: items.length, itemBuilder: (_, i) => SgCarCard(item: items[i], index: i));
          }
          switch (style) {
            case 'big':
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const SizedBox(height: 14),
                    SgFeatureCard(item: items[i], sticker: items[i].featured ? tr('مميز') : (sgTypeNames[type] ?? ''), height: 230),
                  ],
                ]),
              );
            case 'grid':
              return _Grid(items: items, extent: 262, builder: (it, i) => SgRailCard(item: it, index: i, width: double.infinity));
            default:
              return SgRail(
                height: 262,
                itemCount: items.length,
                itemBuilder: (_, i) => SgRailCard(item: items[i], index: i, badge: sgStr(items[i].raw['duration'])),
              );
          }
        },
      ),
    ]);
  }
}

class _Grid extends StatelessWidget {
  final List<SgItem> items;
  final double extent;
  final Widget Function(SgItem, int) builder;
  const _Grid({required this.items, required this.extent, required this.builder});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 16, mainAxisExtent: extent),
          itemBuilder: (_, i) => builder(items[i], i),
        ),
      );
}

class _CartPromo extends StatelessWidget {
  final SgSection s;
  const _CartPromo(this.s);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Material(
          color: SG.purpleSoft,
          borderRadius: SG.signature(28, 90),
          child: InkWell(
            borderRadius: SG.signature(28, 90),
            onTap: () => context.go('/cart'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.subtitle ?? tr('من الباب للباب'), style: SG.body(13, weight: FontWeight.w700, color: SG.purple)),
                const SizedBox(height: 4),
                Text(s.title('رحلتك كلها.. في سلة واحدة'), style: SG.display(22)),
                const SizedBox(height: 12),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final s in [tr('طيران'), tr('تأشيرة'), tr('ترانسفير'), tr('إقامة'), tr('رحلات')]) SgPill(s),
                ]),
                const SizedBox(height: 16),
                SgButton(s.cta ?? tr('ابدأ سلة رحلاتك'), expand: false, height: 48, fontSize: 15, onPressed: () => context.go('/cart')),
              ]),
            ),
          ),
        ),
      );
}

/// Gift shop entry — a store collage, so the shop is easy to find.
class _ShopPromo extends ConsumerWidget {
  final SgSection s;
  const _ShopPromo(this.s);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stores = ref.watch(sgStoresProvider).valueOrNull ?? const <SgStore>[];
    if (stores.isEmpty) return const SizedBox.shrink();
    final images = [for (final x in stores) ...x.images.take(1), for (final x in stores) ...x.images.skip(1)].take(3).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Material(
        color: SG.navy,
        borderRadius: SG.signature(28, 90),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/store'),
          child: SizedBox(
            height: 150,
            child: Row(children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 8, 18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('متجر الهدايا'), style: SG.body(13, weight: FontWeight.w700, color: SG.teal)),
                    const SizedBox(height: 2),
                    Text(s.title('هدايا من شرم لبيتك'), style: SG.display(21, color: Colors.white, height: 1.15)),
                    const Spacer(),
                    Text(s.subtitle ?? trf('{0} متاجر · توصيل لفندقك', [stores.length]), style: SG.body(12, color: SG.onDark)),
                  ]),
                ),
              ),
              SizedBox(
                width: 150,
                child: Row(children: [
                  for (var i = 0; i < images.length; i++) ...[
                    if (i > 0) const SizedBox(width: 3),
                    Expanded(child: SgImage(url: images[i], mood: SgMood.warm, height: 150)),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// One big photo card: the featured item of a service (events by default).
class _Spotlight extends ConsumerWidget {
  final SgSection s;
  const _Spotlight(this.s);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = s.service ?? 'event';
    final ev = ref.watch(sgSearchProvider(SgQuery(type, const {}, 3))).valueOrNull;
    if (ev == null || ev.items.isEmpty) return const SizedBox.shrink();
    final e = ev.items.firstWhere((x) => x.featured, orElse: () => ev.items.first);
    final time = sgStr(e.raw['start_time']);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GestureDetector(
        onTap: () => sgOpenItem(context, e),
        child: SgImage(
          url: e.image,
          mood: type == 'event' ? SgMood.fire : SgMoodGradient.forType(type, 0),
          height: 250,
          darken: true,
          borderRadius: BorderRadius.circular(28),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SgSticker(s.title(type == 'event' ? 'الليلة!' : 'اختيار الأسبوع'), purple: true),
              const Spacer(),
              Text(e.title, style: SG.display(22, color: Colors.white)),
              const SizedBox(height: 4),
              Text(
                [
                  if (time != null) time,
                  if (e.locationName != null) e.locationName!,
                  if ((e.finalPrice ?? 0) > 0) trf(type == 'event' ? 'التذكرة من {0}' : 'من {0}', [sgMoney(e.finalPrice)]),
                ].join(' · '),
                style: SG.body(13, color: const Color(0xFFFFE7C7)),
              ),
              const SizedBox(height: 12),
              SgPill(s.cta ?? tr(type == 'event' ? 'احجز تذكرتك' : 'احجز دلوقتي'), bg: SG.teal, fg: SG.navy, fontSize: 14),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Guides extends ConsumerWidget {
  final SgSection s;
  const _Guides(this.s);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final res = ref.watch(sgGuidesProvider(''));
    final guides = res.valueOrNull?.items ?? const <SgGuide>[];
    if (res.hasValue && guides.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SgSectionHeader(s.title('مرشدين بيتكلموا لغتك'), action: tr('الكل'), onAction: () => context.push('/guides')),
      const SizedBox(height: 14),
      if (!res.hasValue)
        const SgLoading(height: 170)
      else
        SgRail(
          height: 176,
          spacing: 12,
          itemCount: guides.length,
          itemBuilder: (_, i) {
            final g = guides[i];
            const moods = [SgMood.warm, SgMood.stone, SgMood.dawn, SgMood.lagoon];
            return SizedBox(
              width: 148,
              child: SgCardBox(
                padding: const EdgeInsets.all(12),
                onTap: () => context.push('/guide/${g.uuid ?? g.id}'),
                child: Column(children: [
                  SgAvatar(url: g.avatar, size: 72, mood: moods[i % 4]),
                  const SizedBox(height: 8),
                  Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(14, weight: FontWeight.w700, height: 1.3)),
                  Text(g.languagesLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(12, color: SG.muted, height: 1.3)),
                  const SizedBox(height: 2),
                  SgCheckLine(tr('مرخّص'), size: 12, weight: FontWeight.w700, icon: Icons.verified_rounded, expand: false),
                ]),
              ),
            );
          },
        ),
    ]);
  }
}

class _Stays extends ConsumerWidget {
  final SgSection s;
  const _Stays(this.s);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String from(String type) {
      final p = ref.watch(sgSearchProvider(SgQuery(type, const {}, 12))).valueOrNull;
      if (p == null || p.items.isEmpty) return '…';
      final prices = p.items.map((e) => e.finalPrice).whereType<num>().where((x) => x > 0).toList()..sort();
      return prices.isEmpty ? '—' : sgMoney(prices.first);
    }

    // A photo from the list itself, so the cards aren't empty gradients.
    String? photo(String type) {
      final p = ref.watch(sgSearchProvider(SgQuery(type, const {}, 12))).valueOrNull;
      return p?.items.where((e) => e.featured && e.image != null).firstOrNull?.image ?? p?.items.where((e) => e.image != null).firstOrNull?.image;
    }

    Widget card(String title, String type, String route, SgMood mood, BorderRadius r) => Expanded(
          child: GestureDetector(
            onTap: () => context.push(route),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SgImage(url: photo(type), mood: mood, height: 150, borderRadius: r),
              const SizedBox(height: 8),
              Text(title, style: SG.body(15, weight: FontWeight.w700, height: 1.3)),
              Text(trf('الليلة من {0}', [from(type)]), style: SG.body(12, color: SG.muted)),
            ]),
          ),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SgSectionHeader(s.title('نومة على البحر')),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(children: [
          card(tr('فنادق ومنتجعات'), 'hotel', '/hotels', SgMood.sea, SG.signature(24, 70)),
          const SizedBox(width: 12),
          card(tr('شقق فندقية'), 'space', '/apartments', SgMood.room, BorderRadius.circular(24)),
        ]),
      ),
    ]);
  }
}

/// A photo banner from the dashboard; tapping opens its link.
class _Banner extends StatelessWidget {
  final SgSection s;
  const _Banner(this.s);
  @override
  Widget build(BuildContext context) {
    final title = s.title();
    final hasLink = (s.link ?? '').isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Semantics(
        button: hasLink,
        label: title,
        child: GestureDetector(
          onTap: hasLink ? () => sgOpenLink(context, s.link) : null,
          child: SgImage(
            url: s.image,
            mood: SgMood.sea,
            height: 180,
            darken: title.isNotEmpty,
            borderRadius: SG.signature(28, 90),
            child: title.isEmpty && s.cta == null
                ? null
                : Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Spacer(),
                      if (title.isNotEmpty) Text(title, maxLines: 2, style: SG.display(22, color: Colors.white, height: 1.2)),
                      if (s.subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(s.subtitle!, maxLines: 2, style: SG.body(13, color: Colors.white)),
                      ],
                      if (hasLink && s.cta != null) ...[
                        const SizedBox(height: 10),
                        SgPill(s.cta!, bg: SG.teal, fg: SG.navy, fontSize: 14),
                      ],
                    ]),
                  ),
          ),
        ),
      ),
    );
  }
}

/// The gift shops, as a rail of store cards.
class _Stores extends ConsumerWidget {
  final SgSection s;
  const _Stores(this.s);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stores = ref.watch(sgStoresProvider).valueOrNull ?? const <SgStore>[];
    if (stores.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SgSectionHeader(s.title('متاجر الهدايا'), subtitle: s.subtitle, action: tr('الكل'), onAction: () => context.push('/store')),
      const SizedBox(height: 14),
      SgRail(height: 196, itemCount: stores.length, itemBuilder: (_, i) => SgStoreCard(stores[i], i)),
    ]);
  }
}
