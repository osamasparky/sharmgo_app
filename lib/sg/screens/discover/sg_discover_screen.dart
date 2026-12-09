import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../data/sg_api.dart';
import '../../data/sg_models.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_cards.dart';
import '../../widgets/sg_widgets.dart';
import '../../i18n/sg_i18n.dart';

class SgArea {
  final SgLocation loc;
  final LatLng? pos;
  SgArea(this.loc, this.pos);
}

/// Locations with coordinates (`/location/{id}` has map_lat/map_lng).
final sgAreasProvider = FutureProvider<List<SgArea>>((ref) async {
  final api = ref.watch(sgApiProvider);
  final locs = await ref.watch(sgLocationsProvider.future);
  return Future.wait(locs.map((l) async {
    try {
      final d = sgMap((await api.get('/location/${l.id}'))['data']);
      final lat = sgNum(d['map_lat'])?.toDouble();
      final lng = sgNum(d['map_lng'])?.toDouble();
      return SgArea(l, lat != null && lng != null && lat != 0 ? LatLng(lat, lng) : null);
    } catch (_) {
      return SgArea(l, null);
    }
  }));
});

/// Count of items of [type] per location id.
final sgAreaCountProvider = FutureProvider.autoDispose.family<int, (String, int)>((ref, k) async {
  final p = await ref.watch(sgApiProvider).search(k.$1, params: {'location_id': k.$2}, limit: 1);
  return p.total;
});

const _sharm = LatLng(27.93, 34.33);
const _areaMoods = [SgMood.night, SgMood.sea, SgMood.lagoon, SgMood.sand, SgMood.lagoon, SgMood.dawn, SgMood.desert, SgMood.warm];

class SgOsmMap extends StatelessWidget {
  final List<SgArea> areas;
  final int? selected;
  final ValueChanged<SgArea> onTap;
  final String Function(SgArea)? label;
  final MapController? controller;
  const SgOsmMap({super.key, required this.areas, required this.onTap, this.selected, this.label, this.controller});

  @override
  Widget build(BuildContext context) {
    final pts = areas.where((a) => a.pos != null).toList();
    return FlutterMap(
      // Re-fit the camera once the pins arrive.
      key: ValueKey(pts.length),
      mapController: controller,
      options: MapOptions(
        initialCenter: _sharm,
        initialZoom: 10.5,
        initialCameraFit: pts.length > 1
            ? CameraFit.coordinates(coordinates: [for (final a in pts) a.pos!], padding: const EdgeInsets.all(48))
            : null,
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.sharmgo.app',
        ),
        MarkerLayer(markers: [
          for (final a in pts)
            Marker(
              point: a.pos!,
              width: 170,
              height: 40,
              child: Center(
                child: GestureDetector(
                  onTap: () => onTap(a),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: selected == a.loc.id ? SG.purple : Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: const [BoxShadow(color: Color(0x330E1A44), blurRadius: 10, offset: Offset(0, 4))],
                    ),
                    child: Text(label?.call(a) ?? a.loc.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SG.body(12, weight: FontWeight.w700, color: selected == a.loc.id ? Colors.white : SG.navy, height: 1.2)),
                  ),
                ),
              ),
            ),
        ]),
        const RichAttributionWidget(attributions: [TextSourceAttribution('OpenStreetMap contributors')]),
      ],
    );
  }
}

/// AppDiscover — search + map/areas toggle + most booked.
class SgDiscoverScreen extends ConsumerStatefulWidget {
  const SgDiscoverScreen({super.key});
  @override
  ConsumerState<SgDiscoverScreen> createState() => _State();
}

class _State extends ConsumerState<SgDiscoverScreen> {
  bool map = true;
  SgArea? sel;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final areas = ref.watch(sgAreasProvider);
    final popular = ref.watch(sgSearchProvider(const SgQuery('tour', {'orderby': 'rate_high_low'}, 4)));
    return RefreshIndicator(
      color: SG.purple,
      onRefresh: () async {
        ref.invalidate(sgLocationsProvider);
        ref.invalidate(sgAreasProvider);
      },
      child: ListView(padding: EdgeInsets.fromLTRB(0, top + 16, 0, 32), children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('استكشف شرم'), style: SG.display(28)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: Material(
                  color: SG.surface,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => context.push('/search'),
                    child: SizedBox(
                      height: 52,
                      child: Row(children: [
                        const SizedBox(width: 14),
                        const Icon(Icons.search_rounded, color: SG.muted),
                        const SizedBox(width: 8),
                        Text(tr('ابحث عن رحلة، فندق، مكان…'), style: SG.body(15, color: SG.muted)),
                      ]),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SgIconButton(Icons.tune_rounded, bg: SG.navy, fg: Colors.white, size: 52, tooltip: tr('الفلاتر'), onTap: () => context.push('/search')),
            ]),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: SG.surface, borderRadius: BorderRadius.circular(999)),
              child: Row(children: [
                for (final o in [(true, tr('الخريطة')), (false, tr('المناطق'))])
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => map = o.$1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: map == o.$1 ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(999)),
                        child: Text(o.$2, style: SG.body(14, weight: map == o.$1 ? FontWeight.w700 : FontWeight.w600, color: map == o.$1 ? SG.navy : SG.muted)),
                      ),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 14),
          ]),
        ),
        areas.when(
          // The map shows straight away; area pins drop in when coordinates arrive.
          loading: () => map ? _map(const []) : const SgLoading(height: 420),
          error: (e, _) => SgError(error: e, onRetry: () => ref.invalidate(sgAreasProvider)),
          data: (list) => map ? _map(list) : _grid(list),
        ),
        const SizedBox(height: 28),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Text(tr('الأعلى تقييماً'), style: SG.display(21))),
        const SizedBox(height: 12),
        popular.when(
          loading: () => const SgLoading(height: 200),
          error: (e, _) => SgError(error: e),
          data: (p) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(children: [
              for (var i = 0; i < p.items.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SgCardBox(
                    padding: const EdgeInsets.all(10),
                    onTap: () => sgOpenItem(context, p.items[i]),
                    child: Row(children: [
                      SizedBox(width: 26, child: Text('${i + 1}', style: SG.display(22, color: SG.purple))),
                      SgImage(url: p.items[i].image, mood: SgMoodGradient.forType('tour', i), width: 64, height: 64, borderRadius: BorderRadius.circular(16)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.items[i].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(15, weight: FontWeight.w700)),
                          Text(sgItemMeta(p.items[i]), maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(12, color: SG.muted)),
                        ]),
                      ),
                      Text(sgMoney(p.items[i].finalPrice), style: SG.display(15)),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _map(List<SgArea> list) {
    final s = sel;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: SizedBox(
          height: 420,
          child: Stack(children: [
            SgOsmMap(areas: list, selected: s?.loc.id, onTap: (a) => setState(() => sel = a)),
            if (s != null)
              PositionedDirectional(
                start: 12,
                end: 12,
                bottom: 12,
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  elevation: 4,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () => context.push('/area/${s.loc.id}?name=${Uri.encodeComponent(s.loc.title)}'),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(children: [
                        SgImage(url: s.loc.image, mood: SgMood.night, width: 76, height: 76, borderRadius: BorderRadius.circular(16)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(s.loc.title, style: SG.body(16, weight: FontWeight.w700)),
                            if (s.loc.content.isNotEmpty) Text(s.loc.content, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(12, color: SG.muted)),
                            _AreaCounts(s.loc.id),
                          ]),
                        ),
                        const SgIconButton(Icons.arrow_forward_rounded, bg: SG.purple, fg: Colors.white, size: 40),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _grid(List<SgArea> list) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: GridView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: list.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: 150),
          itemBuilder: (_, i) {
            final a = list[i];
            final r = i == 0
                ? SG.signature(24, 70)
                : i == list.length - 1
                    ? const BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(70), bottomLeft: Radius.circular(24), bottomRight: Radius.circular(24))
                    : BorderRadius.circular(24);
            return GestureDetector(
              onTap: () => context.push('/area/${a.loc.id}?name=${Uri.encodeComponent(a.loc.title)}'),
              child: SgImage(
                url: a.loc.image,
                mood: _areaMoods[i % _areaMoods.length],
                borderRadius: r,
                darken: true,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
                    Text(a.loc.title, style: SG.display(18, color: Colors.white)),
                    if (a.loc.content.isNotEmpty)
                      Text(a.loc.content, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(12, color: Colors.white)),
                  ]),
                ),
              ),
            );
          },
        ),
      );
}

class _AreaCounts extends ConsumerWidget {
  final int id;
  const _AreaCounts(this.id);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(sgAreaCountProvider(('tour', id))).valueOrNull;
    final h = ref.watch(sgAreaCountProvider(('hotel', id))).valueOrNull;
    return Text(trf('{0} تجربة · {1} فندق', [t ?? '…', h ?? '…']), style: SG.body(12, weight: FontWeight.w700, color: SG.purple));
  }
}

/// One area: rails per service filtered by location_id.
class SgAreaScreen extends ConsumerWidget {
  final int id;
  final String name;
  const SgAreaScreen({super.key, required this.id, required this.name});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const types = ['tour', 'hotel', 'space', 'boat', 'event', 'museum', 'car'];
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
          SgTopBar(title: name, subtitle: tr('كل اللي في المنطقة')),
          for (final t in types) _AreaRail(type: t, id: id),
        ]),
      ),
    );
  }
}

class _AreaRail extends ConsumerWidget {
  final String type;
  final int id;
  const _AreaRail({required this.type, required this.id});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(sgSearchProvider(SgQuery(type, {'location_id': id}, 8))).valueOrNull;
    if (p == null || p.items.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 24),
      SgSectionHeader(sgTypeNames[type] ?? type, subtitle: '${p.total}'),
      const SizedBox(height: 12),
      SgRail(height: 262, itemCount: p.items.length, itemBuilder: (_, i) => SgRailCard(item: p.items[i], index: i)),
    ]);
  }
}

/// Full-screen map from list pills: areas with item counts for [type].
class SgMapScreen extends ConsumerStatefulWidget {
  final String type;
  const SgMapScreen({super.key, required this.type});
  @override
  ConsumerState<SgMapScreen> createState() => _MapState();
}

class _MapState extends ConsumerState<SgMapScreen> {
  int? sel;
  @override
  Widget build(BuildContext context) {
    final areas = ref.watch(sgAreasProvider);
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      body: Stack(children: [
        areas.when(
          skipLoadingOnReload: true,
          loading: () => SgOsmMap(areas: const [], onTap: (_) {}),
          error: (e, _) => Center(child: SgError(error: e)),
          data: (list) => SgOsmMap(
            areas: list,
            selected: sel,
            label: (a) {
              final c = ref.watch(sgAreaCountProvider((widget.type, a.loc.id))).valueOrNull;
              return c == null ? a.loc.title : '${a.loc.title} · $c';
            },
            onTap: (a) => setState(() => sel = a.loc.id),
          ),
        ),
        PositionedDirectional(top: top + 10, start: 16, child: const SgBackButton(glass: true)),
        if (sel != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _MapResults(type: widget.type, locationId: sel!),
          ),
      ]),
    );
  }
}

class _MapResults extends ConsumerWidget {
  final String type;
  final int locationId;
  const _MapResults({required this.type, required this.locationId});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(sgSearchProvider(SgQuery(type, {'location_id': locationId}, 10)));
    return Container(
      padding: EdgeInsets.only(top: 14, bottom: MediaQuery.of(context).padding.bottom + 14),
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      child: p.when(
        loading: () => const SgLoading(height: 262),
        error: (e, _) => SgError(error: e),
        data: (page) => page.items.isEmpty
            ? SgEmpty(title: tr('مفيش حاجة في المنطقة دي'))
            : SgRail(height: 262, itemCount: page.items.length, itemBuilder: (_, i) => SgRailCard(item: page.items[i], index: i)),
      ),
    );
  }
}
