import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/sg_api.dart';
import '../../data/sg_models.dart';
import '../../i18n/sg_i18n.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_booking.dart';
import '../../widgets/sg_cards.dart';
import '../../widgets/sg_widgets.dart';

// ---------------------------------------------------------------------------
// Flights (AppFlights) — one-way search, date strip, expandable fares
// ---------------------------------------------------------------------------
class SgFlightsScreen extends ConsumerStatefulWidget {
  const SgFlightsScreen({super.key});
  @override
  ConsumerState<SgFlightsScreen> createState() => _FlightsState();
}

class _FlightsState extends ConsumerState<SgFlightsScreen> {
  DateTime day = DateTime.now().add(const Duration(days: 1));
  int pax = 1;
  int? open;
  String sort = 'cheap';

  @override
  Widget build(BuildContext context) {
    final q = SgQuery('flight', {'start': sgDate(day), 'end': sgDate(day.add(const Duration(days: 1)))}, 30);
    final res = ref.watch(sgSearchProvider(q));
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
          SgTopBar(title: tr('طيران إلى شرم')),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                SgChip(tr('ذهاب فقط'), active: true),
                const SizedBox(width: 8),
                Opacity(opacity: .5, child: SgChip(tr('ذهاب وعودة · قريباً'), onTap: () => sgToast(context, tr('الذهاب والعودة قريباً')))),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: SgValueField(
                    label: tr('المغادرة'),
                    value: sgDateLabel(day),
                    icon: Icons.event_rounded,
                    onTap: () async {
                      final v = await sgPickDate(context, initial: day);
                      if (v != null) setState(() => day = v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SgValueField(
                    label: tr('الركاب'),
                    value: trf('{0} {1}', [pax, pax == 1 ? tr('راكب') : tr('ركاب')]),
                    icon: Icons.person_rounded,
                    onTap: () => sgSheet(context,
                        title: tr('الركاب'),
                        builder: (ctx) => StatefulBuilder(
                              builder: (ctx, set) => Padding(
                                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                                child: SgCountRow(title: tr('ركاب'), value: pax, min: 1, max: 9, onChanged: (v) {
                                  set(() {});
                                  setState(() => pax = v);
                                }),
                              ),
                            )),
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              SizedBox(
                height: 64,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: 10,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final d = DateTime.now().add(Duration(days: i + 1));
                    final sel = sgDate(d) == sgDate(day);
                    return SgSelectTileMini(
                      selected: sel,
                      title: sgDateShort(d),
                      onTap: () => setState(() => day = d),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              Row(children: [
                for (final s in [('cheap', tr('الأرخص')), ('fast', tr('الأسرع')), ('early', tr('الأبدر'))])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: SgChip(s.$2, active: sort == s.$1, onTap: () => setState(() => sort = s.$1)),
                  ),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          res.when(
            loading: () => const SgLoading(),
            error: (e, _) => SgError(error: e, onRetry: () => ref.invalidate(sgSearchProvider(q))),
            data: (p) {
              final list = [...p.items];
              DateTime? t(SgItem i, String k) => DateTime.tryParse(sgStr(i.raw[k]) ?? '');
              int mins(SgItem i) {
                final a = t(i, 'departure_time'), b = t(i, 'arrival_time');
                return a == null || b == null ? 9999 : b.difference(a).inMinutes;
              }

              list.sort((a, b) => switch (sort) {
                    'fast' => mins(a).compareTo(mins(b)),
                    'early' => (t(a, 'departure_time') ?? DateTime(2100)).compareTo(t(b, 'departure_time') ?? DateTime(2100)),
                    _ => (a.finalPrice ?? 0).compareTo(b.finalPrice ?? 0),
                  });
              if (list.isEmpty) {
                return SgEmpty(icon: Icons.flight_rounded, title: tr('مفيش رحلات طيران في اليوم ده'), message: tr('جرّب يوم تاني.'));
              }
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(trf('{0} رحلة · الأسعار للراكب', [p.total]), style: SG.body(13, color: SG.muted)),
                  const SizedBox(height: 10),
                  for (var i = 0; i < list.length; i++) _FlightCard(item: list[i], pax: pax, open: open == list[i].id, onToggle: () => setState(() => open = open == list[i].id ? null : list[i].id)),
                  const SizedBox(height: 10),
                  SgCardBox(
                    color: SG.purpleSoft,
                    border: false,
                    onTap: () => context.push('/hotels'),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tr('زوّد فندق وترانسفير'), style: SG.display(16)),
                          Text(tr('وادفع رحلتك كلها مرة واحدة'), style: SG.body(13, color: SG.text2)),
                        ]),
                      ),
                      Text(tr('سلة الرحلة ←'), style: SG.body(13, weight: FontWeight.w700, color: SG.purple)),
                    ]),
                  ),
                ]),
              );
            },
          ),
        ]),
      ),
    );
  }
}

class SgSelectTileMini extends StatelessWidget {
  final bool selected;
  final String title;
  final VoidCallback onTap;
  const SgSelectTileMini({super.key, required this.selected, required this.title, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: selected ? SG.purpleSoft : Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16), side: BorderSide(color: selected ? SG.purple : SG.line, width: selected ? 2 : 1)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            width: 74,
            alignment: Alignment.center,
            child: Text(title, style: SG.body(13, weight: FontWeight.w700, color: selected ? SG.purple : SG.navy)),
          ),
        ),
      );
}

class _FlightCard extends ConsumerStatefulWidget {
  final SgItem item;
  final int pax;
  final bool open;
  final VoidCallback onToggle;
  const _FlightCard({required this.item, required this.pax, required this.open, required this.onToggle});
  @override
  ConsumerState<_FlightCard> createState() => _FlightCardState();
}

class _FlightCardState extends ConsumerState<_FlightCard> {
  bool busy = false;

  String _hm(String? iso) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return '--:--';
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.item;
    final r = i.raw;
    final from = sgMap(r['airport_form'] ?? r['airport_from']);
    final to = sgMap(r['airport_to']);
    final a = DateTime.tryParse(sgStr(r['departure_time']) ?? ''), b = DateTime.tryParse(sgStr(r['arrival_time']) ?? '');
    final dur = a != null && b != null ? b.difference(a) : null;
    String code(Map<String, dynamic> m) => sgStr(m['code']) ?? (sgStr(m['name']) ?? '').split(' ').first;
    final detail = widget.open ? ref.watch(sgDetailProvider(('flight', i.id))).valueOrNull : null;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(border: Border.all(color: widget.open ? SG.purple : SG.line), borderRadius: BorderRadius.circular(22)),
      child: Column(children: [
        InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: widget.onToggle,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              Row(children: [
                Text(sgStr(sgMap(r['airline'])['name']) ?? '', style: SG.body(13, weight: FontWeight.w700)),
                const SizedBox(width: 6),
                SgTag(tr('مباشر')),
                const Spacer(),
                Text(sgStr(r['code']) ?? '', style: SG.body(12, color: SG.muted)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Column(children: [Text(_hm(sgStr(r['departure_time'])), style: SG.display(20)), Text(code(from), style: SG.body(12, color: SG.muted))]),
                Expanded(
                  child: Column(children: [
                    Text(dur == null ? '' : trf('{0}{1} د', [dur.inHours > 0 ? trf('{0} س ', [dur.inHours]) : '', dur.inMinutes % 60]), style: SG.body(11, color: SG.muted)),
                    const Row(children: [Expanded(child: Divider(thickness: 1.5)), Icon(Icons.flight_rounded, size: 16, color: SG.purple), Expanded(child: Divider(thickness: 1.5))]),
                  ]),
                ),
                Column(children: [Text(_hm(sgStr(r['arrival_time'])), style: SG.display(20)), Text(code(to), style: SG.body(12, color: SG.muted))]),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Text(i.title, style: SG.body(12, color: SG.muted)),
                const Spacer(),
                Text.rich(TextSpan(style: SG.body(12, color: SG.muted), children: [
                  TextSpan(text: tr('من ')),
                  TextSpan(text: sgMoney(i.finalPrice), style: SG.display(17)),
                ])),
              ]),
            ]),
          ),
        ),
        if (widget.open)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: detail == null
                ? const SgLoading(height: 80)
                : Column(children: [
                    for (final seat in sgList(detail.j['flight_seat']))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(sgStr(sgMap(seat['seat_type'])['name']) == 'Economy' ? tr('اقتصادي') : (sgStr(sgMap(seat['seat_type'])['name']) == 'Business' ? tr('رجال الأعمال') : sgStr(sgMap(seat['seat_type'])['name']) ?? ''),
                                  style: SG.body(15, weight: FontWeight.w700)),
                              Text(trf('{0} للراكب · {1} لـ {2}', [sgMoney(sgNum(seat['price'])), sgMoney((sgNum(seat['price']) ?? 0) * widget.pax), widget.pax]),
                                  style: SG.body(12, color: SG.muted)),
                            ]),
                          ),
                          SgButton(tr('اختار'), expand: false, height: 42, fontSize: 14, loading: busy, onPressed: () async {
                            setState(() => busy = true);
                            await sgAddToCart(context, ref, {
                              'service_id': i.id,
                              'service_type': 'flight',
                              'flight_seat': [
                                {
                                  'id': sgInt(seat['id']),
                                  'price': sgNum(seat['price']),
                                  'number': widget.pax,
                                  'seat_type': {'code': sgStr(sgMap(seat['seat_type'])['code'])},
                                }
                              ],
                            });
                            if (mounted) setState(() => busy = false);
                          }),
                        ]),
                      ),
                  ]),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Cars (AppCars) — transfer vs daily rental, vehicle list
// ---------------------------------------------------------------------------
/// Every car with its fixed-price transfer routes (`trip_routes` only comes with the detail).
final sgCarsWithRoutesProvider = FutureProvider.autoDispose<List<(SgItem, List<Map<String, dynamic>>)>>((ref) async {
  final api = ref.watch(sgApiProvider);
  final page = await api.search('car', limit: 50);
  return Future.wait(page.items.map((c) async {
    try {
      final d = await api.detail('car', c.id);
      return (c, sgList(d.j['trip_routes']));
    } catch (_) {
      return (c, <Map<String, dynamic>>[]);
    }
  }));
});

class SgCarsScreen extends ConsumerStatefulWidget {
  const SgCarsScreen({super.key});
  @override
  ConsumerState<SgCarsScreen> createState() => _CarsState();
}

class _CarsState extends ConsumerState<SgCarsScreen> {
  bool transfer = true;
  // transfer
  String? from, to;
  DateTime? date;
  int pax = 2;
  // daily rental
  DateTimeRange? range;
  final pickUp = TextEditingController();
  int? carId;
  bool busy = false;

  @override
  void dispose() {
    pickUp.dispose();
    super.dispose();
  }

  int get days => range == null ? 0 : range!.end.difference(range!.start).inDays + 1;

  Future<void> _pickOption(String title, List<String> options, ValueChanged<String> onPick, String? current) async {
    final v = await sgSheet<String>(context,
        title: title,
        builder: (ctx) => ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
              for (final o in options)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SgSelectTile(
                    selected: o == current,
                    onTap: () => Navigator.pop(ctx, o),
                    child: Text(o, style: SG.body(15, weight: FontWeight.w600)),
                  ),
                ),
            ]));
    if (v != null) onPick(v);
  }

  Widget _field(String label, String value, IconData icon, VoidCallback onTap, {bool empty = false}) => Material(
        color: SG.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Row(children: [
              Icon(icon, size: 20, color: SG.purple),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: SG.body(11, color: SG.muted)),
                  Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SG.body(14, weight: FontWeight.w700, color: empty ? SG.muted : SG.navy)),
                ]),
              ),
              const Icon(Icons.expand_more_rounded, color: SG.muted),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final res = ref.watch(sgCarsWithRoutesProvider);
    final all = res.valueOrNull ?? const [];
    final routes = [for (final c in all) ...c.$2];
    final froms = {for (final r in routes) sgStr(r['from']) ?? ''}..remove('');
    final f = from ?? froms.firstOrNull;
    final tos = {for (final r in routes) if (sgStr(r['from']) == f) sgStr(r['to']) ?? ''}..remove('');

    Map<String, dynamic>? routeOf((SgItem, List<Map<String, dynamic>>) c) =>
        c.$2.where((r) => sgStr(r['from']) == f && sgStr(r['to']) == to).firstOrNull;

    // Cars that fit: transfer → serve the chosen route and seat everyone; rental → any car.
    final cars = transfer
        ? all.where((c) => (to == null || routeOf(c) != null) && sgInt(c.$1.raw['passenger'], 99) >= pax && c.$2.isNotEmpty).toList()
        : all;
    num priceOf((SgItem, List<Map<String, dynamic>>) c) {
      if (transfer) {
        final r = routeOf(c);
        return sgNum(r?['price']) ?? c.$2.map((r) => sgNum(r['price']) ?? 0).fold<num>(1 << 30, (a, b) => b < a ? b : a);
      }
      return c.$1.finalPrice ?? 0;
    }

    final chosen = cars.where((c) => c.$1.id == carId).firstOrNull;
    final ready = chosen != null && (transfer ? (to != null && date != null && routeOf(chosen) != null) : range != null);
    final total = chosen == null ? 0 : (transfer ? priceOf(chosen) : priceOf(chosen) * days);

    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
          SgTopBar(title: tr('السيارات والترانسفير'), subtitle: tr('من المطار.. لكل حتة في سيناء')),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Row(children: [
              Expanded(
                  child: SgChip(tr('ترانسفير بسعر ثابت'),
                      active: transfer, softActive: true, height: 44, onTap: () => setState(() => transfer = true))),
              const SizedBox(width: 8),
              Expanded(
                  child: SgChip(tr('إيجار باليوم'),
                      active: !transfer, softActive: true, height: 44, onTap: () => setState(() => transfer = false))),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(border: Border.all(color: SG.line), borderRadius: BorderRadius.circular(24)),
              child: Column(children: transfer
                  ? [
                      _field(tr('من'), f ?? tr('…'), Icons.flight_land_rounded,
                          () => _pickOption(tr('من'), froms.toList(), (v) => setState(() {
                                from = v;
                                to = null;
                              }), f)),
                      const SizedBox(height: 8),
                      _field(tr('إلى'), to ?? tr('اختار وجهتك'), Icons.place_rounded,
                          () => _pickOption(tr('إلى'), tos.toList(), (v) => setState(() => to = v), to),
                          empty: to == null),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(
                          child: _field(tr('التاريخ'), date == null ? tr('اختار اليوم') : sgDateShort(date!), Icons.event_rounded, () async {
                            final v = await sgPickDate(context, initial: date);
                            if (v != null) setState(() => date = v);
                          }, empty: date == null),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            height: 58,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(color: SG.surface, borderRadius: BorderRadius.circular(18)),
                            child: Row(children: [
                              IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: pax > 1 ? () => setState(() => pax--) : null,
                                  icon: const Icon(Icons.remove_rounded, size: 18)),
                              Expanded(
                                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  Text(tr('الركاب'), style: SG.body(11, color: SG.muted)),
                                  Text('$pax', style: SG.body(15, weight: FontWeight.w800)),
                                ]),
                              ),
                              IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: pax < 20 ? () => setState(() => pax++) : null,
                                  icon: const Icon(Icons.add_rounded, size: 18)),
                            ]),
                          ),
                        ),
                      ]),
                    ]
                  : [
                      TextField(
                        controller: pickUp,
                        decoration: InputDecoration(
                          hintText: tr('الاستلام: فندقك أو المطار'),
                          prefixIcon: const Icon(Icons.place_rounded, color: SG.purple),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _field(
                        tr('من — إلى'),
                        range == null
                            ? tr('اختار الأيام')
                            : trf('{0} ← {1} · {2}', [sgDateShort(range!.start), sgDateShort(range!.end), trf('{0} يوم', [days])]),
                        Icons.date_range_rounded,
                        () async {
                          final v = await sgPickRange(context, initial: range);
                          if (v != null) setState(() => range = v);
                        },
                        empty: range == null,
                      ),
                    ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 4),
            child: Text(tr('اختار العربية'), style: SG.display(19)),
          ),
          if (transfer && to != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(trf('{0} ← {1} · سعر ثابت للعربية كلها', [f, to]), style: SG.body(12, color: SG.muted)),
            ),
          res.when(
            loading: () => const Padding(padding: EdgeInsets.all(20), child: SgListSkeleton(height: 110)),
            error: (e, _) => SgError(error: e, onRetry: () => ref.invalidate(sgCarsWithRoutesProvider)),
            data: (_) => cars.isEmpty
                ? SgEmpty(
                    title: tr('مفيش عربية مناسبة'),
                    message: transfer ? tr('جرّب عدد ركاب أقل أو وجهة تانية.') : null,
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(children: [
                      for (final c in cars)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SgSelectTile(
                            selected: carId == c.$1.id,
                            padding: const EdgeInsets.all(10),
                            onTap: () => setState(() => carId = c.$1.id),
                            child: Row(children: [
                              SgImage(url: c.$1.image, mood: SgMood.sunset, width: 96, height: 74, borderRadius: BorderRadius.circular(16)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(c.$1.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(15, weight: FontWeight.w700)),
                                  Text(sgItemMeta(c.$1), maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(12, color: SG.muted)),
                                  GestureDetector(
                                    onTap: () => sgOpenItem(context, c.$1),
                                    child: Text(tr('التفاصيل'), style: SG.body(12, weight: FontWeight.w700, color: SG.blue)),
                                  ),
                                ]),
                              ),
                              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                if (transfer && to == null) Text(tr('من'), style: SG.body(11, color: SG.muted)),
                                Text(sgMoney(priceOf(c)), style: SG.display(17)),
                                Text(transfer ? tr('للمشوار') : tr('لليوم'), style: SG.body(11, color: SG.muted)),
                              ]),
                            ]),
                          ),
                        ),
                    ]),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: SG.tealSoft, borderRadius: BorderRadius.circular(22)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final t in [tr('السواق مستنيك في الوصول بلافتة باسمك'), tr('بنتابع رحلتك لو اتأخرت'), tr('السعر نهائي من غير مفاجآت')])
                  Padding(padding: const EdgeInsets.only(bottom: 4), child: SgCheckLine(t)),
              ]),
            ),
          ),
        ]),
      ),
      bottomNavigationBar: chosen == null
          ? null
          : SgBottomBar(
              caption: transfer
                  ? (to == null ? tr('اختار الوجهة') : (date == null ? tr('اختار اليوم') : chosen.$1.title))
                  : (range == null ? tr('اختار الأيام') : trf('{0} · {1}', [chosen.$1.title, trf('{0} يوم', [days])])),
              price: ready ? sgMoney(total) : '—',
              cta: tr('احجز'),
              loading: busy,
              onPressed: !ready
                  ? null
                  : () async {
                      setState(() => busy = true);
                      final body = <String, dynamic>{'service_id': chosen.$1.id, 'service_type': 'car', 'number': 1};
                      if (transfer) {
                        body.addAll({
                          'booking_type': 'trip',
                          'trip_route_id': sgInt(routeOf(chosen)!['id']),
                          'start_date': sgDate(date!),
                          'end_date': sgDate(date!),
                        });
                      } else {
                        body.addAll({
                          'start_date': sgDate(range!.start),
                          'end_date': sgDate(range!.end),
                          'pick_up': pickUp.text.trim(),
                          'drop_off': pickUp.text.trim(),
                        });
                      }
                      await sgAddToCart(context, ref, body);
                      if (mounted) setState(() => busy = false);
                    },
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Events (AppEvents) — dark, 7-day picker, featured + list
// ---------------------------------------------------------------------------
class SgEventsScreen extends ConsumerStatefulWidget {
  const SgEventsScreen({super.key});
  @override
  ConsumerState<SgEventsScreen> createState() => _EventsState();
}

class _EventsState extends ConsumerState<SgEventsScreen> {
  DateTime day = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final q = SgQuery('event', {'start': sgDate(day), 'end': sgDate(day)}, 20);
    final res = ref.watch(sgSearchProvider(q));
    final top = MediaQuery.of(context).padding.top;
    final days = [tr('الاتنين'), tr('التلات'), tr('الأربع'), tr('الخميس'), tr('الجمعة'), tr('السبت'), tr('الحد')];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SG.navy,
        body: ListView(padding: EdgeInsets.fromLTRB(0, top + 8, 0, 32), children: [
          SgTopBar(title: tr('الفعاليات'), fg: Colors.white, glass: true),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: Text(tr('شرم بالليل\nحكاية تانية.'), style: SG.display(30, color: Colors.white, height: 1.25)),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 74,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: 7,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final d = DateTime.now().add(Duration(days: i));
                final sel = sgDate(d) == sgDate(day);
                return GestureDetector(
                  onTap: () => setState(() => day = d),
                  child: Container(
                    width: 64,
                    decoration: BoxDecoration(
                      color: sel ? SG.purple : SG.navy2,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: sel ? SG.purple : const Color(0x22FFFFFF)),
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(i == 0 ? tr('النهارده') : (i == 1 ? tr('بكرة') : days[d.weekday - 1]), style: SG.body(11, color: sel ? Colors.white : SG.onDark, height: 1.2)),
                      Text('${d.day}', style: SG.display(20, color: Colors.white, height: 1.3)),
                    ]),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 18),
          res.when(
            loading: () => const SgLoading(),
            error: (e, _) => SgError(error: e, onRetry: () => ref.invalidate(sgSearchProvider(q))),
            data: (p) {
              if (p.items.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(30),
                  child: Text(tr('مفيش فعاليات في اليوم ده.. جرّب يوم تاني.'), textAlign: TextAlign.center, style: SG.body(15, color: SG.onDark)),
                );
              }
              final f = p.items.firstWhere((e) => e.featured, orElse: () => p.items.first);
              final rest = p.items.where((e) => e != f).toList();
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SgFeatureCard(
                    item: f,
                    sticker: sgDate(day) == sgDate(DateTime.now()) ? tr('الليلة!') : sgDateShort(day),
                    mood: SgMood.fire,
                    height: 300,
                    subtitle: [if (sgStr(f.raw['start_time']) != null) sgStr(f.raw['start_time'])!, if (f.locationName != null) f.locationName!, trf('من {0}', [sgMoney(f.finalPrice)])].join(' · '),
                    cta: tr('احجز'),
                  ),
                ),
                if (rest.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 26, 20, 12),
                    child: Text(tr('كمان في اليوم ده'), style: SG.display(19, color: Colors.white)),
                  ),
                  for (var i = 0; i < rest.length; i++)
                    InkWell(
                      onTap: () => sgOpenItem(context, rest[i]),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        child: Row(children: [
                          SizedBox(
                            width: 56,
                            child: Text(sgStr(rest[i].raw['start_time']) ?? '', style: SG.display(15, color: SG.teal)),
                          ),
                          SgImage(url: rest[i].image, mood: i.isEven ? SgMood.party : SgMood.night, width: 64, height: 64, borderRadius: BorderRadius.circular(16)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(rest[i].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(15, weight: FontWeight.w700, color: Colors.white)),
                              Text(trf('{0} · من {1}', [rest[i].locationName ?? '', sgMoney(rest[i].finalPrice)]), style: SG.body(12, color: SG.onDark)),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                ],
              ]);
            },
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Museums (AppMuseums) — editorial numbered list
// ---------------------------------------------------------------------------
class SgMuseumsScreen extends ConsumerWidget {
  const SgMuseumsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final res = ref.watch(sgSearchProvider(const SgQuery('museum', {}, 20)));
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
          SgTopBar(title: tr('المتاحف والمعالم')),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
            child: Text(tr('شرم أقدم من البحر اللي تعرفه'), style: SG.display(24)),
          ),
          res.when(
            loading: () => const Padding(padding: EdgeInsets.all(20), child: SgListSkeleton()),
            error: (e, _) => SgError(error: e, onRetry: () => ref.invalidate(sgSearchProvider)),
            data: (p) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(children: [
                for (var i = 0; i < p.items.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: GestureDetector(
                      onTap: () => sgOpenItem(context, p.items[i]),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SgImage(
                          url: p.items[i].image,
                          mood: i.isEven ? SgMood.stone : SgMood.dawn,
                          height: 200,
                          borderRadius: i.isEven ? SG.signature(26, 90) : BorderRadius.circular(26),
                          child: Stack(children: [
                            if (sgStr(p.items[i].raw['start_time']) != null)
                              PositionedDirectional(top: 12, start: 12, child: SgPill(trf('بيفتح {0}', [sgStr(p.items[i].raw['start_time'])]))),
                          ]),
                        ),
                        const SizedBox(height: 10),
                        Text(trf('{0} · {1}', [(i + 1).toString().padLeft(2, '0'), p.items[i].locationName ?? tr('معلم')]), style: SG.body(12, weight: FontWeight.w700, color: SG.purple)),
                        Text(p.items[i].title, style: SG.display(19)),
                        Text(
                          [if (sgStr(p.items[i].raw['duration']) != null) sgStr(p.items[i].raw['duration'])!, (p.items[i].finalPrice ?? 0) == 0 ? tr('دخول مجاني') : trf('من {0}', [sgMoney(p.items[i].finalPrice)])].join(' · '),
                          style: SG.body(13, color: SG.muted),
                        ),
                        const SizedBox(height: 10),
                        Row(children: [
                          Expanded(child: SgButton(tr('احجز تذكرة'), height: 44, fontSize: 14, onPressed: () => sgOpenItem(context, p.items[i]))),
                          const SizedBox(width: 8),
                          Expanded(child: SgButton(tr('جولة بمرشد'), kind: SgButtonKind.outline, height: 44, fontSize: 14, onPressed: () => context.push('/guides'))),
                        ]),
                      ]),
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
