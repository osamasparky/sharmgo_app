import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/sg_api.dart';
import '../../data/sg_models.dart';
import '../../theme/sg_theme.dart';
import '../../i18n/sg_i18n.dart';
import '../../widgets/sg_booking.dart';
import '../../widgets/sg_cards.dart';
import '../../widgets/sg_widgets.dart';
import 'sg_detail_screens.dart' show sgBoatByDayProvider;

final sgFiltersProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, type) async {
  final m = await ref.watch(sgApiProvider).get('/$type/filters');
  // data is a list of {title, field, data}
  final out = <String, dynamic>{};
  for (final f in sgList(m['data'])) {
    final field = sgStr(f['field']);
    if (field != null) out[field] = f['data'];
  }
  return out;
});

class SgListConfig {
  final String type;
  final String title;
  final String noun; // "تجربة", "فندق"…
  final bool categoryTiles; // tour: cat_id tiles with mood images
  final bool locationChips;
  final bool termChips;
  final bool featuredHero;
  final String sectionTitle;
  final bool hourDayToggle; // boats
  SgListConfig({
    required this.type,
    required this.title,
    required this.noun,
    this.categoryTiles = false,
    this.locationChips = false,
    this.termChips = false,
    this.featuredHero = false,
    this.sectionTitle = 'الكل',
    this.hourDayToggle = false,
  });

  static SgListConfig of(String type) {
    switch (type) {
      case 'hotel':
        return SgListConfig(type: 'hotel', title: tr('الفنادق'), noun: tr('فندق'), locationChips: true, termChips: true, sectionTitle: tr('كل الفنادق'));
      case 'space':
        return SgListConfig(
            type: 'space', title: tr('الشقق الفندقية'), noun: tr('شقة'), locationChips: true, termChips: true, sectionTitle: tr('كل الشقق'));
      case 'boat':
        return SgListConfig(
            type: 'boat', title: tr('المراكب واليخوت'), noun: tr('مركب'), termChips: true, hourDayToggle: true, featuredHero: true, sectionTitle: tr('كل المراكب'));
      case 'tour':
      default:
        return SgListConfig(
            type: 'tour', title: tr('الرحلات'), noun: tr('تجربة'), categoryTiles: true, featuredHero: true, sectionTitle: tr('كل التجارب'));
    }
  }
}

List<(String, String)> get _orderby => [
  ('', tr('الأنسب')),
  ('price_low_high', tr('السعر: من الأقل')),
  ('price_high_low', tr('السعر: من الأعلى')),
  ('rate_high_low', tr('الأعلى تقييماً')),
  ('new', tr('الأحدث')),
];

/// AppTours / AppHotels / AppApartments / AppBoats.
class SgServiceListScreen extends ConsumerStatefulWidget {
  final String type;
  final Map<String, dynamic> initialParams;
  const SgServiceListScreen({super.key, required this.type, this.initialParams = const {}});

  @override
  ConsumerState<SgServiceListScreen> createState() => _SgServiceListScreenState();
}

class _SgServiceListScreenState extends ConsumerState<SgServiceListScreen> {
  SgListConfig get cfg => SgListConfig.of(widget.type);
  late Map<String, dynamic> params = {...widget.initialParams};
  final items = <SgItem>[];
  int page = 1, total = 0, pages = 1;
  bool loading = true, loadingMore = false;
  Object? error;
  bool byDay = false;
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
    scroll.addListener(() {
      if (scroll.position.pixels > scroll.position.maxScrollExtent - 600 && !loadingMore && page < pages) _more();
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final p = await ref.read(sgApiProvider).search(widget.type, params: params, page: 1, limit: 10);
      if (!mounted) return;
      setState(() {
        items
          ..clear()
          ..addAll(p.items);
        total = p.total;
        pages = p.totalPages;
        page = 1;
        loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e;
          loading = false;
        });
      }
    }
  }

  Future<void> _more() async {
    setState(() => loadingMore = true);
    try {
      final p = await ref.read(sgApiProvider).search(widget.type, params: params, page: page + 1, limit: 10);
      if (!mounted) return;
      setState(() {
        items.addAll(p.items);
        page++;
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => loadingMore = false);
    }
  }

  void _set(String k, dynamic v) {
    setState(() {
      if (v == null || params[k] == v) {
        params.remove(k);
      } else {
        params[k] = v;
      }
    });
    _load();
  }

  Future<void> _sort() async {
    final v = await sgSheet<String>(context,
        title: tr('ترتيب حسب'),
        builder: (ctx) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final o in _orderby)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SgSelectTile(
                      selected: (params['orderby'] ?? '') == o.$1,
                      onTap: () => Navigator.pop(ctx, o.$1),
                      child: Text(o.$2, style: SG.body(15, weight: FontWeight.w600)),
                    ),
                  ),
              ]),
            ));
    if (v != null) _set('orderby', v.isEmpty ? null : v);
  }

  bool get _isStay => widget.type == 'hotel' || widget.type == 'space';

  String get _areaName {
    final id = params['location_id'];
    if (id == null) return tr('شرم');
    final locs = ref.watch(sgLocationsProvider).valueOrNull ?? const [];
    return locs.where((l) => '${l.id}' == '$id').firstOrNull?.title ?? tr('شرم');
  }

  /// Per-night price + total for the chosen nights (AppHotels card).
  Widget _stayPrice(SgItem i, SgStay stay) {
    final p = i.finalPrice;
    if (p == null || p <= 0) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Text(tr('الليلة'), style: SG.body(11, color: SG.muted)),
      Text(sgMoney(p), style: SG.display(18)),
      Text(trf('{0} لـ {1}', [sgMoney(p * stay.nights * (widget.type == 'hotel' ? stay.rooms : 1)), sgNightsLabel(stay.nights)]),
          style: SG.body(11, color: SG.muted)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final stay = ref.watch(sgStayProvider);
    final featured = cfg.featuredHero && params.isEmpty ? items.where((e) => e.featured).firstOrNull : null;
    final rest = featured == null ? items : items.where((e) => e != featured).toList();

    return Scaffold(
      body: Stack(children: [
        RefreshIndicator(
          color: SG.purple,
          onRefresh: _load,
          child: CustomScrollView(controller: scroll, slivers: [
            SliverToBoxAdapter(child: SizedBox(height: top + 4)),
            SliverToBoxAdapter(
              child: SgTopBar(
                title: cfg.title,
                subtitle: _isStay
                    ? '$_areaName · ${sgDateShort(stay.range.start)}–${sgDateShort(stay.range.end)}'
                    : (loading ? '…' : '$total ${cfg.noun}'),
                trailing: SgIconButton(Icons.search_rounded, tooltip: tr('بحث'), onTap: () => context.push('/search?type=${widget.type}')),
              ),
            ),
            if (_isStay)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: SgStayBar(withRooms: widget.type == 'hotel'),
                ),
              ),
            if (cfg.hourDayToggle) SliverToBoxAdapter(child: _hourDay()),
            if (cfg.categoryTiles) SliverToBoxAdapter(child: _categoryTiles()),
            SliverToBoxAdapter(child: _chips()),
            if (loading)
              const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(20), child: SgListSkeleton()))
            else if (error != null)
              SliverToBoxAdapter(child: SgError(error: error, onRetry: _load))
            else if (items.isEmpty)
              SliverToBoxAdapter(
                child: SgEmpty(
                  title: tr('مفيش نتايج بالفلاتر دي'),
                  message: tr('جرّب تشيل فلتر أو تغيّر المنطقة.'),
                  action: params.isEmpty ? null : tr('امسح الفلاتر'),
                  onAction: () {
                    params.clear();
                    _load();
                  },
                ),
              )
            else ...[
              if (featured != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: SgFeatureCard(item: featured),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 26, 20, 14),
                  child: _isStay
                      ? Text(
                          trf('{0} {1} في {2} · الأسعار لـ {3}', [total, cfg.noun, _areaName, sgNightsLabel(stay.nights)]),
                          style: SG.body(13, weight: FontWeight.w600, color: SG.muted))
                      : Text(tr(cfg.sectionTitle), style: SG.display(19)),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList.separated(
                  itemCount: rest.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 26),
                  itemBuilder: (_, i) => SgListCard(
                    item: rest[i],
                    index: i,
                    badge: _badge(rest[i]),
                    price: _isStay ? _stayPrice(rest[i], stay) : null,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: loadingMore ? const SgLoading(height: 80) : const SizedBox(height: 110),
              ),
            ],
          ]),
        ),
        Positioned(
          bottom: 24 + MediaQuery.of(context).padding.bottom,
          left: 0,
          right: 0,
          child: Center(child: _mapSortPill()),
        ),
      ]),
    );
  }

  String? _badge(SgItem i) {
    switch (i.type) {
      case 'tour':
        return sgStr(i.raw['duration']);
      case 'boat':
        final g = sgInt(i.raw['max_guest']);
        return g > 0 ? trf('حتى {0} فرد', [g]) : null;
      case 'space':
        final b = sgInt(i.raw['bed']);
        return b > 0 ? trf('{0} سرير', [b]) : null;
      default:
        return i.locationName;
    }
  }

  Widget _mapSortPill() => Material(
        color: SG.navy,
        shape: const StadiumBorder(),
        elevation: 6,
        shadowColor: const Color(0x660E1A44),
        child: IntrinsicHeight(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => context.push('/map?type=${widget.type}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Row(children: [
                  const Icon(Icons.map_outlined, color: Colors.white, size: 18),
                  const SizedBox(width: 6),
                  Text(tr('الخريطة'), style: SG.body(14, weight: FontWeight.w700, color: Colors.white, height: 1.2)),
                ]),
              ),
            ),
            const VerticalDivider(color: Color(0x33FFFFFF), width: 1, indent: 10, endIndent: 10),
            InkWell(
              customBorder: const StadiumBorder(),
              onTap: _sort,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Text(tr('ترتيب ▾'), style: SG.body(14, weight: FontWeight.w700, color: Colors.white, height: 1.2)),
              ),
            ),
          ]),
        ),
      );

  Widget _hourDay() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: SG.surface, borderRadius: BorderRadius.circular(999)),
          child: Row(children: [
            for (final o in [(false, tr('بالساعة')), (true, tr('باليوم'))])
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() => byDay = o.$1);
                    ref.read(sgBoatByDayProvider.notifier).state = o.$1;
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: byDay == o.$1 ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: byDay == o.$1 ? SG.cardShadow : null,
                    ),
                    child: Text(o.$2,
                        style: SG.body(14, weight: byDay == o.$1 ? FontWeight.w700 : FontWeight.w600, color: byDay == o.$1 ? SG.navy : SG.muted)),
                  ),
                ),
              ),
          ]),
        ),
      );

  Widget _categoryTiles() {
    final f = ref.watch(sgFiltersProvider(widget.type)).valueOrNull;
    final cats = sgList(f?['cat_id']);
    if (cats.isEmpty) return const SizedBox(height: 8);
    const moods = [SgMood.lagoon, SgMood.sea, SgMood.desert, SgMood.dawn, SgMood.sunset, SgMood.night];
    final cur = params['cat_id[]'];
    Widget tile(String label, SgMood mood, bool active, VoidCallback onTap) => GestureDetector(
          onTap: onTap,
          child: SizedBox(
            width: 72,
            child: Column(children: [
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: active ? SG.purple : Colors.transparent, width: 2),
                ),
                child: SgImage(mood: mood, width: 60, height: 60, borderRadius: BorderRadius.circular(20)),
              ),
              const SizedBox(height: 6),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SG.body(12, weight: active ? FontWeight.w800 : FontWeight.w600, color: active ? SG.purple : SG.navy, height: 1.2)),
            ]),
          ),
        );
    return SizedBox(
      height: 112,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        children: [
          tile(tr('الكل'), SgMood.sea, cur == null, () => _set('cat_id[]', null)),
          for (var i = 0; i < cats.length; i++)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 10),
              child: tile(
                (sgStr(cats[i]['name']) ?? '').replaceFirst(tr('رحلات '), '').replaceFirst(tr('رحلة '), ''),
                moods[i % moods.length],
                '$cur' == '${cats[i]['id']}',
                () => _set('cat_id[]', sgInt(cats[i]['id'])),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chips() {
    final chips = <Widget>[];
    if (cfg.locationChips) {
      final locs = ref.watch(sgLocationsProvider).valueOrNull ?? const [];
      chips.add(SgChip(tr('كل شرم'), active: params['location_id'] == null, onTap: () => _set('location_id', null)));
      for (final l in locs.take(8)) {
        chips.add(SgChip(l.title, active: '${params['location_id']}' == '${l.id}', onTap: () => _set('location_id', l.id)));
      }
    }
    if (cfg.termChips) {
      final f = ref.watch(sgFiltersProvider(widget.type)).valueOrNull;
      final groups = sgList(f?['terms']);
      for (final g in groups.take(2)) {
        for (final t in sgList(g['terms']).take(5)) {
          final id = sgInt(t['id']);
          chips.add(SgChip(sgStr(t['name']) ?? '', active: '${params['terms[]']}' == '$id', onTap: () => _set('terms[]', id)));
        }
      }
    }
    if (widget.type == 'hotel') {
      chips.add(SgChip(tr('5 نجوم'), active: '${params['star_rate[]']}' == '5', onTap: () => _set('star_rate[]', 5)));
    }
    chips.add(SgChip(tr('السعر ▾'), active: params['orderby'] != null, onTap: _sort));
    return SizedBox(
      height: 58,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
        itemCount: chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => chips[i],
      ),
    );
  }
}
