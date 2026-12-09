import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/sg_api.dart';
import '../../data/sg_guest_cart.dart';
import '../../data/sg_models.dart';
import '../../i18n/sg_i18n.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_booking.dart';
import '../../widgets/sg_cards.dart';
import '../../widgets/sg_widgets.dart';
import 'sg_detail_scaffold.dart';

// The gift shop is multi-vendor: every vendor with published products is a
// store, products sit in shared categories. Landing → store → product → cart.

const _catIcons = [
  Icons.card_giftcard_rounded,
  Icons.spa_rounded,
  Icons.water_drop_rounded,
  Icons.scuba_diving_rounded,
  Icons.diamond_outlined,
  Icons.checkroom_rounded,
  Icons.local_florist_rounded,
  Icons.palette_outlined,
];

/// Every category any store sells in, in first-seen order.
List<(int, String)> _categories(List<SgStore> stores) {
  final seen = <int, String>{};
  for (final s in stores) {
    for (final c in s.categories) {
      seen.putIfAbsent(c.$1, () => c.$2);
    }
  }
  return seen.entries.map((e) => (e.key, e.value)).toList();
}

Widget _cartButton(WidgetRef ref, BuildContext context) {
  final n = ref.watch(sgCartBadgeProvider);
  return SgIconButton(
    Icons.shopping_bag_outlined,
    tooltip: tr('السلة'),
    onTap: () => context.go('/cart'),
    badge: n == 0
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(color: SG.danger, borderRadius: BorderRadius.circular(9)),
            child: Text('$n', style: SG.body(11, weight: FontWeight.w800, color: Colors.white)),
          ),
  );
}

// ---------------------------------------------------------------------------
// Landing
// ---------------------------------------------------------------------------
class SgShopScreen extends ConsumerStatefulWidget {
  final int? category;
  const SgShopScreen({super.key, this.category});
  @override
  ConsumerState<SgShopScreen> createState() => _ShopState();
}

class _ShopState extends ConsumerState<SgShopScreen> {
  late int? cat = widget.category;
  String sort = '';
  String q = '';
  final search = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    search.dispose();
    super.dispose();
  }

  SgQuery get _query => SgQuery('product', {
        if (cat != null) 'cat_id[]': cat,
        if (sort.isNotEmpty) 'orderby': sort,
        if (q.isNotEmpty) 'service_name': q,
      }, 40);

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final stores = ref.watch(sgStoresProvider);
    final storeList = stores.valueOrNull ?? const <SgStore>[];
    final cats = _categories(storeList);
    final featured = ref.watch(sgSearchProvider(const SgQuery('product', {'is_featured': 1}, 10)));
    final deals = ref.watch(sgSearchProvider(const SgQuery('product', {'on_sale': 1}, 10)));
    final grid = ref.watch(sgSearchProvider(_query));
    final browsing = cat != null || q.isNotEmpty;

    return RefreshIndicator(
      color: SG.purple,
      onRefresh: () async {
        ref.invalidate(sgStoresProvider);
        ref.invalidate(sgSearchProvider);
      },
      child: ListView(padding: EdgeInsets.only(top: top + 8, bottom: 32), children: [
        // Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            if (context.canPop()) ...[const SgBackButton(), const SizedBox(width: 10)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('متجر الهدايا'), style: SG.display(26)),
                Text(
                  storeList.isEmpty ? tr('هدايا وتذكارات من شرم') : trf('{0} متاجر · توصيل لفندقك', [storeList.length]),
                  style: SG.body(13, color: SG.muted),
                ),
              ]),
            ),
            _cartButton(ref, context),
          ]),
        ),
        const SizedBox(height: 14),
        // Search
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            controller: search,
            textInputAction: TextInputAction.search,
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 450), () => setState(() => q = v.trim()));
            },
            decoration: InputDecoration(
              hintText: tr('دوّر على هدية، عطر، بهارات…'),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: q.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        search.clear();
                        setState(() => q = '');
                      }),
            ),
          ),
        ),
        if (!browsing) ...[
          const SizedBox(height: 16),
          _Hero(featured.valueOrNull?.items ?? const []),
          const SizedBox(height: 14),
          const _Perks(),
        ],
        // Categories
        if (cats.isNotEmpty) ...[
          const SizedBox(height: 22),
          SgSectionHeader(tr('الأقسام')),
          const SizedBox(height: 12),
          SizedBox(
            height: 96,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: cats.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) {
                final id = i == 0 ? null : cats[i - 1].$1;
                final label = i == 0 ? tr('الكل') : cats[i - 1].$2;
                final on = cat == id;
                return GestureDetector(
                  onTap: () => setState(() => cat = id),
                  child: SizedBox(
                    width: 76,
                    child: Column(children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          color: on ? SG.purple : SG.purpleSoft,
                          borderRadius: i.isEven ? SG.signature(20, 50) : BorderRadius.circular(20),
                        ),
                        child: Icon(i == 0 ? Icons.grid_view_rounded : _catIcons[(i - 1) % _catIcons.length],
                            color: on ? Colors.white : SG.purple),
                      ),
                      const SizedBox(height: 6),
                      Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: SG.body(12, weight: on ? FontWeight.w800 : FontWeight.w600, color: on ? SG.purple : SG.navy)),
                    ]),
                  ),
                );
              },
            ),
          ),
        ],
        if (!browsing) ...[
          // Stores
          if (storeList.isNotEmpty) ...[
            const SizedBox(height: 22),
            SgSectionHeader(tr('المتاجر'), subtitle: tr('تجار شرم ودهب وسيناء في مكان واحد')),
            const SizedBox(height: 12),
            SgRail(height: 214, itemCount: storeList.length, itemBuilder: (_, i) => SgStoreCard(storeList[i], i)),
          ] else if (stores.isLoading)
            const SgLoading(height: 200),
          // Featured
          if ((featured.valueOrNull?.items ?? const []).isNotEmpty) ...[
            const SizedBox(height: 26),
            SgSectionHeader(tr('مختارات Sharm GO')),
            const SizedBox(height: 12),
            SgRail(
              height: 262,
              itemCount: featured.value!.items.length,
              itemBuilder: (_, i) => SizedBox(width: 168, child: SgProductCard(featured.value!.items[i], index: i)),
            ),
          ],
          // Deals
          if ((deals.valueOrNull?.items ?? const []).isNotEmpty) ...[
            const SizedBox(height: 26),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12),
              padding: const EdgeInsets.only(top: 16, bottom: 16),
              decoration: BoxDecoration(color: SG.tealSoft, borderRadius: SG.signature(30, 90)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(children: [
                    const Icon(Icons.local_offer_rounded, color: SG.tealDark),
                    const SizedBox(width: 8),
                    Expanded(child: Text(tr('عروض النهارده'), style: SG.display(20, color: SG.tealDark))),
                  ]),
                ),
                const SizedBox(height: 12),
                SgRail(
                  height: 262,
                  itemCount: deals.value!.items.length,
                  itemBuilder: (_, i) => SizedBox(width: 150, child: SgProductCard(deals.value!.items[i], index: i + 1)),
                ),
              ]),
            ),
          ],
        ],
        // All products
        const SizedBox(height: 26),
        SgSectionHeader(
          browsing
              ? (q.isNotEmpty ? trf('نتائج "{0}"', [q]) : (cats.where((c) => c.$1 == cat).firstOrNull?.$2 ?? ''))
              : tr('كل المنتجات'),
          subtitle: grid.valueOrNull == null ? null : trf('{0} منتج', [grid.value!.total]),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            for (final s in [('', tr('المميز')), ('price_low_high', tr('الأرخص')), ('price_high_low', tr('الأغلى')), ('best_selling', tr('الأكثر مبيعًا'))])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: SgChip(s.$2, height: 34, softActive: true, active: sort == s.$1, onTap: () => setState(() => sort = s.$1)),
              ),
          ]),
        ),
        const SizedBox(height: 14),
        grid.when(
          loading: () => const SgLoading(),
          error: (e, _) => SgError(error: e, onRetry: () => ref.invalidate(sgSearchProvider(_query))),
          data: (p) => p.items.isEmpty
              ? SgEmpty(
                  icon: Icons.storefront_rounded,
                  title: browsing ? tr('مفيش منتجات هنا') : tr('المتجر بيتجهز'),
                  message: browsing ? tr('جرّب قسم تاني أو كلمة تانية.') : tr('المنتجات هتنزل قريب.'),
                )
              : _ProductGrid(p.items),
        ),
      ]),
    );
  }
}

class _Hero extends StatelessWidget {
  final List<SgItem> featured;
  const _Hero(this.featured);

  @override
  Widget build(BuildContext context) {
    final pick = featured.take(3).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        height: 190,
        decoration: BoxDecoration(gradient: SgMood.desert.gradient, borderRadius: SG.signature(30, 100)),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          // Fanned product photos on the trailing side.
          for (var i = pick.length - 1; i >= 0; i--)
            PositionedDirectional(
              end: 10.0 + i * 34,
              top: 30.0 + i * 10,
              child: Transform.rotate(
                angle: (i - 1) * 0.12,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 6))],
                  ),
                  child: SgImage(url: pick[i].image, mood: SgMood.studio, width: 84, height: 106, borderRadius: BorderRadius.circular(17)),
                ),
              ),
            ),
          PositionedDirectional(
            start: 18,
            top: 18,
            bottom: 18,
            width: 160,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SgSticker(tr('هدايا شرم')),
              const Spacer(),
              Text(tr('من سيناء لشنطتك'), style: SG.display(22, color: Colors.white, height: 1.15)),
              const SizedBox(height: 4),
              Text(tr('شغل إيد وبهارات وعطور — بتوصل لفندقك'), style: SG.body(12, color: Colors.white, height: 1.35)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Perks extends StatelessWidget {
  const _Perks();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(children: [
          for (final p in [
            (Icons.delivery_dining_rounded, tr('توصيل للفندق')),
            (Icons.verified_rounded, tr('تجار موثوقين')),
            (Icons.payments_outlined, tr('دفع مع رحلتك')),
          ])
            Expanded(
              child: Container(
                margin: const EdgeInsetsDirectional.only(end: 8),
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                decoration: BoxDecoration(color: SG.surface, borderRadius: BorderRadius.circular(16)),
                child: Column(children: [
                  Icon(p.$1, size: 20, color: SG.purple),
                  const SizedBox(height: 4),
                  Text(p.$2, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(11, weight: FontWeight.w700)),
                ]),
              ),
            ),
        ]),
      );
}

class SgStoreCard extends StatelessWidget {
  final SgStore s;
  final int index;
  const SgStoreCard(this.s, this.index, {super.key});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => context.push('/store/${s.id}'),
        child: SizedBox(
          width: 236,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              height: 132,
              child: Stack(clipBehavior: Clip.none, children: [
                // Collage: one big photo + two small.
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: index.isEven ? SG.signature(24, 70) : BorderRadius.circular(24),
                    child: Row(children: [
                      Expanded(flex: 3, child: SgImage(url: s.images.elementAtOrNull(0), mood: SgMood.warm, height: 132)),
                      const SizedBox(width: 3),
                      Expanded(
                        flex: 2,
                        child: Column(children: [
                          Expanded(child: SgImage(url: s.images.elementAtOrNull(1), mood: SgMood.sand)),
                          const SizedBox(height: 3),
                          Expanded(child: SgImage(url: s.images.elementAtOrNull(2), mood: SgMood.studio)),
                        ]),
                      ),
                    ]),
                  ),
                ),
                PositionedDirectional(
                  start: 12,
                  bottom: -18,
                  child: Container(
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                    child: SgAvatar(url: s.avatar, size: 44, initials: s.name.characters.firstOrNull),
                  ),
                ),
                PositionedDirectional(top: 10, end: 10, child: SgPill(trf('{0} منتج', [s.total]))),
              ]),
            ),
            const SizedBox(height: 24),
            Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(15, weight: FontWeight.w800)),
            Text(
              [if (s.city != null) s.city!, ...s.categories.take(2).map((c) => c.$2)].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SG.body(12, color: SG.muted),
            ),
          ]),
        ),
      );
}

class _ProductGrid extends StatelessWidget {
  final List<SgItem> items;
  const _ProductGrid(this.items);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: GridView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 18, mainAxisExtent: 262),
          itemBuilder: (_, i) => SgProductCard(items[i], index: i),
        ),
      );
}

/// Product tile: photo (wish + sale badge), store, title, price, quick add.
class SgProductCard extends ConsumerStatefulWidget {
  final SgItem it;
  final int index;
  const SgProductCard(this.it, {super.key, this.index = 0});
  @override
  ConsumerState<SgProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends ConsumerState<SgProductCard> {
  bool busy = false;

  Future<void> _quickAdd() async {
    final it = widget.it;
    if (sgBool(it.raw['is_variable'])) return sgOpenItem(context, it);
    setState(() => busy = true);
    await sgAddToCart(context, ref, {'service_id': it.id, 'service_type': 'product', 'qty': 1}, then: 'stay');
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.it;
    final store = sgStr(sgMap(it.raw['vendor'])['name']);
    final inStock = it.raw['in_stock'] != false;
    return GestureDetector(
      onTap: () => sgOpenItem(context, it),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SgImage(
          url: it.image,
          mood: SgMood.studio,
          height: 168,
          borderRadius: widget.index.isEven ? SG.signature(24, 60) : BorderRadius.circular(24),
          child: Stack(children: [
            if (it.hasDiscount)
              PositionedDirectional(
                top: 10,
                start: 10,
                child: SgPill('\u2066−${(((it.price! - it.salePrice!) / it.price!) * 100).round()}%\u2069', bg: SG.danger, fg: Colors.white),
              ),
            if (!inStock) PositionedDirectional(top: 10, start: 10, child: SgPill(tr('نفدت الكمية'))),
            PositionedDirectional(top: 8, end: 8, child: SgWishButton(item: it, size: 34)),
          ]),
        ),
        const SizedBox(height: 8),
        if (store != null)
          Text(store, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(11, weight: FontWeight.w700, color: SG.purple)),
        Text(it.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(14, weight: FontWeight.w700, height: 1.3)),
        const SizedBox(height: 2),
        Row(children: [
          Expanded(
            child: Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 6, children: [
              Text(sgMoney(it.finalPrice), style: SG.display(16)),
              if (it.hasDiscount)
                Text(sgMoney(it.price),
                    style: SG.body(12, color: SG.muted).copyWith(decoration: TextDecoration.lineThrough)),
            ]),
          ),
          SgIconButton(
            busy ? Icons.hourglass_top_rounded : Icons.add_rounded,
            size: 34,
            bg: inStock ? SG.purple : SG.line,
            fg: Colors.white,
            tooltip: tr('ضيف للسلة'),
            onTap: inStock && !busy ? _quickAdd : null,
          ),
        ]),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Store page
// ---------------------------------------------------------------------------
class SgStoreScreen extends ConsumerStatefulWidget {
  final int id;
  const SgStoreScreen({super.key, required this.id});
  @override
  ConsumerState<SgStoreScreen> createState() => _StoreState();
}

class _StoreState extends ConsumerState<SgStoreScreen> {
  int? cat;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final store = ref.watch(sgStoresProvider).valueOrNull?.where((s) => s.id == widget.id).firstOrNull;
    final q = SgQuery('product', {'vendor_id': widget.id, if (cat != null) 'cat_id[]': cat}, 60);
    final res = ref.watch(sgSearchProvider(q));
    return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
      SizedBox(
        height: 230 + top,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            bottom: 34,
            child: SgImage(
              url: store?.images.firstOrNull,
              mood: SgMood.warm,
              darken: true,
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
            ),
          ),
          PositionedDirectional(top: top + 8, start: 20, child: const SgBackButton(glass: true)),
          PositionedDirectional(top: top + 8, end: 20, child: _cartButton(ref, context)),
          PositionedDirectional(
            start: 20,
            end: 20,
            bottom: 0,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Container(
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
                child: SgAvatar(url: store?.avatar, size: 80, initials: store?.name.characters.firstOrNull),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 40),
                  child: Text(store?.name ?? '', maxLines: 2, style: SG.display(22, color: Colors.white, height: 1.15)),
                ),
              ),
            ]),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (store?.city != null) SgTag(store!.city!, bg: SG.surface, fg: SG.navy),
            if (store != null) SgTag(trf('{0} منتج', [store.total])),
            SgTag(tr('توصيل لفندقك'), bg: SG.tealSoft, fg: SG.tealDark),
          ]),
          if (store?.bio != null) ...[
            const SizedBox(height: 10),
            Text(store!.bio!, style: SG.body(14, color: SG.text2, height: 1.6)),
          ],
        ]),
      ),
      if ((store?.categories.length ?? 0) > 1) ...[
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            for (final c in [(null, tr('الكل')), ...store!.categories.map((c) => (c.$1, c.$2))])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: SgChip(c.$2, height: 34, softActive: true, active: cat == c.$1, onTap: () => setState(() => cat = c.$1)),
              ),
          ]),
        ),
      ],
      const SizedBox(height: 16),
      res.when(
        loading: () => const SgLoading(),
        error: (e, _) => SgError(error: e, onRetry: () => ref.invalidate(sgSearchProvider(q))),
        data: (p) => p.items.isEmpty
            ? SgEmpty(icon: Icons.storefront_rounded, title: tr('مفيش منتجات هنا'))
            : _ProductGrid(p.items),
      ),
    ]);
  }
}

// ---------------------------------------------------------------------------
// Product detail
// ---------------------------------------------------------------------------
class SgProductDetail extends ConsumerStatefulWidget {
  final SgDetail d;
  const SgProductDetail(this.d, {super.key});
  @override
  ConsumerState<SgProductDetail> createState() => _ProductDetailState();
}

class _ProductDetailState extends ConsumerState<SgProductDetail> {
  int qty = 1;
  bool busy = false;
  final picked = <int, int>{}; // attribute id → term id

  List<Map<String, dynamic>> get _attrs => sgList(widget.d.j['variation_attributes']);
  List<Map<String, dynamic>> get _variations => sgList(widget.d.j['variations']);

  /// The variation matching every picked term (null until all are picked).
  Map<String, dynamic>? get _variation {
    if (_attrs.isEmpty || picked.length < _attrs.length) return null;
    final want = picked.values.toSet();
    return _variations.where((v) {
      final ids = (v['term_ids'] is List ? v['term_ids'] as List : const []).map((e) => sgInt(e)).toSet();
      return ids.containsAll(want);
    }).firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final vendor = sgMap(d.j['vendor']);
    final variable = sgBool(d.j['is_variable']);
    final v = _variation;
    final unit = v != null ? (sgNum(v['price']) ?? d.finalPrice ?? 0) : (d.finalPrice ?? 0);
    final inStock = v != null ? v['in_stock'] != false : d.j['in_stock'] != false;
    final maxQty = sgInt(v?['quantity'] ?? d.j['quantity'], 20).clamp(1, 20);
    final needPick = variable && v == null;

    return SgDetailPage(
      d: d,
      mood: SgMood.studio,
      aboutTitle: tr('عن المنتج'),
      tags: [
        if (d.category != null) SgTag(d.category!),
        if (!inStock) SgTag(tr('نفدت الكمية'), bg: SG.dangerSoft, fg: SG.danger),
      ],
      facts: [
        (tr('التوصيل'), tr('لفندقك أو لبيتك'), true),
        (tr('المتوفر'), inStock ? tr('متوفر') : tr('نفدت الكمية'), false),
      ],
      booking: [
        if (vendor.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: SgCardBox(
              padding: const EdgeInsets.all(12),
              onTap: () => context.push('/store/${sgInt(vendor['id'])}'),
              child: Row(children: [
                SgAvatar(url: sgStr(vendor['avatar']), size: 46, initials: (sgStr(vendor['name']) ?? '').characters.firstOrNull),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('بيبيعه'), style: SG.body(12, color: SG.muted)),
                    Text(sgStr(vendor['name']) ?? '', style: SG.body(15, weight: FontWeight.w800)),
                  ]),
                ),
                Text(tr('زور المتجر'), style: SG.body(13, weight: FontWeight.w700, color: SG.blue)),
                const Icon(Icons.chevron_right_rounded, color: SG.blue),
              ]),
            ),
          ),
        for (final a in _attrs)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sgStr(sgMap(a['translation'])['name']) ?? sgStr(a['name']) ?? '', style: SG.body(14, weight: FontWeight.w800)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final t in sgList(a['terms']))
                  SgChip(
                    sgStr(sgMap(t['translation'])['name']) ?? sgStr(t['name']) ?? '',
                    height: 36,
                    softActive: true,
                    active: picked[sgInt(a['id'])] == sgInt(t['id']),
                    onTap: () => setState(() => picked[sgInt(a['id'])] = sgInt(t['id'])),
                  ),
              ]),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: SgCountRow(title: tr('الكمية'), value: qty.clamp(1, maxQty), min: 1, max: maxQty, onChanged: (n) => setState(() => qty = n)),
        ),
      ],
      bottomBar: SgBottomBar(
        price: sgMoney(unit * qty),
        caption: needPick ? tr('اختار المواصفات') : trf('{0} قطعة', [qty]),
        cta: inStock ? tr('ضيف للسلة') : tr('نفدت الكمية'),
        loading: busy,
        onPressed: !inStock
            ? null
            : () async {
                if (needPick) {
                  sgToast(context, tr('اختار المواصفات الأول'), error: true);
                  return;
                }
                setState(() => busy = true);
                await sgAddToCart(context, ref, {
                  'service_id': d.id,
                  'service_type': 'product',
                  'qty': qty,
                  if (v != null) 'variation_id': sgInt(v['id']),
                });
                if (mounted) setState(() => busy = false);
              },
      ),
    );
  }
}
