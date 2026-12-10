import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:go_router/go_router.dart';

import '../../data/sg_api.dart';
import '../../data/sg_models.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_booking.dart';
import '../../widgets/sg_widgets.dart';
import 'sg_detail_scaffold.dart';
import 'sg_shop_screens.dart';
import '../../i18n/sg_i18n.dart';

/// Boats list "بالساعة / باليوم" toggle → default mode of the boat detail.
final sgBoatByDayProvider = StateProvider<bool>((ref) => false);

/// `/s/:type/:id` — loads the detail and dispatches to the right screen.
class SgDetailRoute extends ConsumerWidget {
  final String type;
  final int id;
  const SgDetailRoute({super.key, required this.type, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final res = ref.watch(sgDetailProvider((type, id)));
    return res.when(
      loading: () => const Scaffold(body: SgLoading(height: double.infinity)),
      error: (e, _) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            const SgTopBar(title: ''),
            Expanded(child: Center(child: SgError(error: e, onRetry: () => ref.invalidate(sgDetailProvider((type, id)))))),
          ]),
        ),
      ),
      data: (d) {
        switch (type) {
          case 'hotel':
            return _HotelDetail(d);
          case 'space':
            return _SpaceDetail(d);
          case 'boat':
            return _BoatDetail(d);
          case 'car':
            return _CarDetail(d);
          case 'event':
          case 'museum':
            return _TicketDetail(d);
          case 'product':
            return SgProductDetail(d);
          case 'visa':
            return _VisaDetail(d);
          case 'tour':
          default:
            return _TourDetail(d);
        }
      },
    );
  }
}

String _nights(int n) => n == 1 ? tr('ليلة') : (n == 2 ? tr('ليلتين') : trf('{0} ليالي', [n]));

// ---------------------------------------------------------------------------
// Tour (AppExperience) → AppCheckout
// ---------------------------------------------------------------------------
class _TourDetail extends StatelessWidget {
  final SgDetail d;
  const _TourDetail(this.d);

  @override
  Widget build(BuildContext context) {
    final minP = d.n('min_people')?.toInt();
    final maxP = d.n('max_people')?.toInt();
    return SgDetailPage(
      d: d,
      mood: SgMood.sea,
      aboutTitle: tr('ليه الرحلة دي؟'),
      tags: [
        if (d.category != null) SgPill(d.category!, bg: SG.surface),
        if (d.duration != null) SgPill.teal(d.duration!),
      ],
      facts: [
        (tr('المدة'), d.duration ?? '', false),
        (tr('المكان'), d.locationName ?? d.address ?? '', false),
        (tr('الأفراد'), minP != null && maxP != null ? trf('من {0} لـ {1}', [minP, maxP]) : '', false),
        (tr('الحجز'), tr('تأكيد فوري · ادفع مرة واحدة'), true),
      ],
      afterAbout: [SgTimeline(d.itinerary)],
      mapTitle: tr('نقطة التحرك'),
      bottomBar: SgBottomBar(
        caption: tr('من'),
        price: trf('{0} / للفرد', [sgMoney(d.finalPrice)]),
        cta: tr('اختار المعاد'),
        onPressed: () => context.push('/book/tour/${d.id}'),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Hotel (AppHotelDetail) — dates + room picker with quantity per room type
// ---------------------------------------------------------------------------
class _HotelDetail extends ConsumerStatefulWidget {
  final SgDetail d;
  const _HotelDetail(this.d);
  @override
  ConsumerState<_HotelDetail> createState() => _HotelDetailState();
}

class _HotelDetailState extends ConsumerState<_HotelDetail> {
  // Starts from the dates/guests picked on the hotels list.
  late DateTimeRange range = ref.read(sgStayProvider).range;
  late int adults = ref.read(sgStayProvider).adults, children = ref.read(sgStayProvider).children;
  List<Map<String, dynamic>> rooms = [];

  void _remember() => ref.read(sgStayProvider.notifier).update((s) => s.copyWith(range: range, adults: adults, children: children));
  final sel = <int, int>{};
  bool loading = true, busy = false;
  String? error;

  int get nights => range.end.difference(range.start).inDays.clamp(1, 60);

  @override
  void initState() {
    super.initState();
    _rooms();
  }

  Future<void> _rooms() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final m = await ref.read(sgApiProvider).availability('hotel', widget.d.id, {
        'start_date': sgDate(range.start),
        'end_date': sgDate(range.end),
        'adults': adults,
        'children': children,
      });
      if (!mounted) return;
      setState(() {
        rooms = sgList(m['rooms']);
        sel.clear();
        if (rooms.isNotEmpty) sel[sgInt(rooms.first['id'])] = 1;
        loading = false;
      });
    } on SgApiException catch (e) {
      if (mounted) {
        setState(() {
          rooms = [];
          error = e.message;
          loading = false;
        });
      }
    }
  }

  num get total {
    num t = 0;
    for (final r in rooms) {
      t += (sgNum(r['price']) ?? 0) * (sel[sgInt(r['id'])] ?? 0);
    }
    return t;
  }

  int get roomCount => sel.values.fold(0, (a, b) => a + b);

  Future<void> _book() async {
    setState(() => busy = true);
    await sgAddToCart(context, ref, {
      'service_id': widget.d.id,
      'service_type': 'hotel',
      'start_date': sgDate(range.start),
      'end_date': sgDate(range.end),
      'adults': adults,
      'children': children,
      'rooms': [
        for (final r in rooms) {'id': sgInt(r['id']), 'number_selected': sel[sgInt(r['id'])] ?? 0},
      ],
    });
    if (mounted) setState(() => busy = false);
  }

  Future<void> _guests() async {
    await sgSheet(context,
        title: tr('الضيوف'),
        builder: (ctx) => StatefulBuilder(
              builder: (ctx, set) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SgCountRow(title: tr('بالغين'), value: adults, min: 1, max: 20, onChanged: (v) => set(() => adults = v)),
                  SgCountRow(title: tr('أطفال'), value: children, max: 10, onChanged: (v) => set(() => children = v)),
                  const SizedBox(height: 12),
                  SgButton(tr('تمام'), onPressed: () => Navigator.pop(ctx)),
                ]),
              ),
            ));
    setState(() {});
    _remember();
    _rooms();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final stars = d.n('star_rate')?.toInt() ?? 0;
    return SgDetailPage(
      d: d,
      mood: SgMood.sea,
      aboutTitle: tr('عن الفندق'),
      mapTitle: tr('المكان'),
      tags: [if (stars > 0) SgPill('★' * stars, bg: SG.surface, fg: SG.purple)],
      facts: [
        (tr('الدخول'), d.s('check_in_time') ?? '', false),
        (tr('الخروج'), d.s('check_out_time') ?? '', false),
      ],
      booking: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Row(children: [
            Expanded(
              child: SgValueField(
                label: '${sgDateShort(range.start)} $sgArrow ${sgDateShort(range.end)}',
                value: _nights(nights),
                icon: Icons.calendar_month_rounded,
                onTap: () async {
                  final r = await sgPickRange(context, initial: range, help: tr('الوصول والمغادرة'));
                  if (r != null) {
                    setState(() => range = r);
                    _remember();
                    _rooms();
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SgValueField(
                label: tr('الضيوف'),
                value: trf('{0} بالغين{1}', [adults, children > 0 ? ' · ${trf('{0} أطفال', [children])}' : '']),
                icon: Icons.people_alt_rounded,
                onTap: _guests,
              ),
            ),
          ]),
        ),
        SgH2(tr('اختار غرفتك')),
        if (loading)
          const SgLoading(height: 160)
        else if (rooms.isEmpty)
          SgEmpty(icon: Icons.bed_rounded, title: tr('مفيش غرف متاحة في المعاد ده'), message: error ?? tr('جرّب تواريخ تانية.'))
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(children: [for (final r in rooms) _roomCard(r)]),
          ),
      ],
      bottomBar: SgBottomBar(
        caption: '${roomCount == 1 ? tr('غرفة') : trf('{0} غرف', [roomCount])} · ${_nights(nights)}',
        price: roomCount == 0 ? '—' : sgMoney(total),
        note: tr('الدفع مرة واحدة مع سلة رحلاتك'),
        cta: tr('احجز'),
        loading: busy,
        onPressed: roomCount == 0 ? null : _book,
      ),
    );
  }

  Widget _roomCard(Map<String, dynamic> r) {
    final id = sgInt(r['id']);
    final n = sel[id] ?? 0;
    final max = sgInt(r['number'], 1);
    final meta = [
      sgPlain(sgStr(r['size_html'])),
      if (sgStr(r['adults_html']) != null) trf('بالغين {0}', [sgPlain(sgStr(r['adults_html']))]),
      if (sgStr(r['beds_html']) != null) trf('سراير {0}', [sgPlain(sgStr(r['beds_html']))]),
    ].where((e) => e.isNotEmpty).join(' · ');
    final terms = sgList(r['terms']).expand((g) => sgList(g['child'])).map((t) => sgStr(t['title'])).whereType<String>().take(3).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        border: Border.all(color: n > 0 ? SG.purple : SG.line, width: n > 0 ? 1.6 : 1),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SgImage(
          url: sgStr(r['image']),
          mood: SgMood.room,
          height: 150,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(23)),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(sgStr(r['title']) ?? '', style: SG.display(16, weight: FontWeight.w800)),
                  if (meta.isNotEmpty) Text(meta, style: SG.body(12, color: SG.muted)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(sgMoney(sgNum(r['price'])), style: SG.display(18)),
                Text(trf('لـ {0}', [_nights(nights)]), style: SG.body(11, color: SG.muted)),
              ]),
            ]),
            if (terms.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final t in terms) SgTag(t, bg: SG.surface, fg: SG.navy)]),
            ],
            const SizedBox(height: 10),
            Row(children: [
              Text(trf('متاح {0}', [max]), style: SG.body(12, color: SG.muted)),
              const Spacer(),
              SgStepper(value: n, max: max, onChanged: (v) => setState(() => sel[id] = v)),
            ]),
          ]),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Apartment (AppApartmentDetail) — range + guests + price breakdown
// ---------------------------------------------------------------------------
class _SpaceDetail extends ConsumerStatefulWidget {
  final SgDetail d;
  const _SpaceDetail(this.d);
  @override
  ConsumerState<_SpaceDetail> createState() => _SpaceDetailState();
}

class _SpaceDetailState extends ConsumerState<_SpaceDetail> {
  late DateTimeRange? range = ref.read(sgStayProvider).range;
  late int adults = ref.read(sgStayProvider).adults, children = ref.read(sgStayProvider).children;
  bool busy = false;

  int get nights => range == null ? 0 : range!.end.difference(range!.start).inDays.clamp(1, 90);

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final price = d.finalPrice ?? 0;
    final maxG = d.n('max_guests')?.toInt() ?? 10;
    final sub = price * nights;
    return SgDetailPage(
      d: d,
      mood: SgMood.room,
      aboutTitle: tr('عن الشقة'),
      tags: [SgPill(trf('شقة كاملة{0}', [d.locationName != null ? ' · ${d.locationName}' : '']), bg: SG.surface)],
      facts: [
        (tr('سراير'), '${d.n('bed') ?? '—'}', false),
        (tr('حمام'), '${d.n('bathroom') ?? '—'}', false),
        (tr('المساحة'), d.n('square') != null ? trf('{0} م²', [d.n('square')]) : '', false),
        (tr('الأفراد'), trf('حتى {0}', [maxG]), false),
      ],
      booking: [
        SgH2(tr('مواعيدك')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            SgValueField(
              label: range == null ? tr('اختار الوصول والمغادرة') : '${sgDateShort(range!.start)} $sgArrow ${sgDateShort(range!.end)}',
              value: range == null ? tr('التواريخ') : _nights(nights),
              icon: Icons.calendar_month_rounded,
              onTap: () async {
                final r = await sgPickRange(context, initial: range);
                if (r != null) setState(() => range = r);
              },
            ),
            const SizedBox(height: 8),
            SgCountRow(title: tr('بالغين'), value: adults, min: 1, max: maxG, onChanged: (v) => setState(() => adults = v)),
            if (d.j['allow_children'] == null || sgBool(d.j['allow_children']))
              SgCountRow(title: tr('أطفال'), value: children, max: maxG, onChanged: (v) => setState(() => children = v)),
            if (range != null)
              SgSummary(
                lines: [('${sgMoney(price)} × ${_nights(nights)}', sgMoney(sub))],
                total: sgMoney(sub),
              ),
          ]),
        ),
      ],
      bottomBar: SgBottomBar(
        price: range == null ? trf('{0} / ليلة', [sgMoney(price)]) : sgMoney(sub),
        caption: range == null ? null : _nights(nights),
        cta: range == null ? tr('اختار التواريخ') : tr('احجز الشقة'),
        loading: busy,
        onPressed: () async {
          if (range == null) {
            final r = await sgPickRange(context);
            if (r != null) setState(() => range = r);
            return;
          }
          setState(() => busy = true);
          await sgAddToCart(context, ref, {
            'service_id': d.id,
            'service_type': 'space',
            'start_date': sgDate(range!.start),
            'end_date': sgDate(range!.end),
            'adults': adults,
            'children': children,
          });
          if (mounted) setState(() => busy = false);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Boat (AppBoatDetail) — hour/day, start slots, hours stepper (≥2), extras
// ---------------------------------------------------------------------------
class _BoatDetail extends ConsumerStatefulWidget {
  final SgDetail d;
  const _BoatDetail(this.d);
  @override
  ConsumerState<_BoatDetail> createState() => _BoatDetailState();
}

class _BoatDetailState extends ConsumerState<_BoatDetail> {
  late bool byDay = ref.read(sgBoatByDayProvider);
  DateTime? day = DateTime.now().add(const Duration(days: 1));
  String start = '10:00';
  int hours = 2, days = 1, guests = 2;
  Set<int> extras = {};
  Map<int, int> extraCounts = {};
  bool busy = false;

  static int _min(String? t, int fallback) {
    final p = (t ?? '').split(':');
    final h = int.tryParse(p.isNotEmpty ? p[0] : '');
    if (h == null) return fallback;
    return h * 60 + (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
  }

  static String _hhmm(int m) => '${(m ~/ 60 % 24).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  Future<void> _pickTime(List<String> slots) async {
    final v = await sgSheet<String>(context,
        title: tr('ميعاد الطلوع'),
        builder: (ctx) => GridView.count(
              shrinkWrap: true,
              crossAxisCount: 4,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [for (final s in slots) SgChip(s, active: start == s, onTap: () => Navigator.of(ctx).pop(s))],
            ));
    if (v != null && mounted) setState(() => start = v);
  }

  /// Hourly start times inside the boat's operating window, leaving room to be back the same day.
  List<String> _slots(SgDetail d) {
    final from = _min(d.s('time_from'), 6 * 60);
    var to = _min(d.s('time_to'), 20 * 60);
    if (to <= from) to = 23 * 60;
    final last = to < 24 * 60 - hours * 60 ? to : 24 * 60 - hours * 60;
    return [for (var m = from; m <= last; m += 60) _hhmm(m)];
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final pH = d.n('price_per_hour') ?? d.finalPrice ?? 0;
    final pD = d.n('price_per_day') ?? 0;
    final canDay = pD > 0;
    final mode = byDay && canDay;
    final base = mode ? pD * days : pH * hours;
    final maxGuests = (d.n('max_guest') ?? 0).toInt();
    if (maxGuests > 0 && guests > maxGuests) guests = maxGuests;
    final slots = _slots(d);
    if (slots.isNotEmpty && !slots.contains(start)) start = slots.contains('10:00') ? '10:00' : slots.first;
    final ex = SgExtras.estimate(d.extraPrices, extras, people: guests, days: days, hours: hours, counts: extraCounts);
    final total = base + ex;
    return SgDetailPage(
      d: d,
      mood: SgMood.lagoon,
      aboutTitle: tr('عن المركب'),
      tags: [SgPill(trf('مركب{0}', [d.locationName != null ? ' · ${d.locationName}' : '']), bg: SG.surface)],
      facts: [
        (tr('الطول'), d.s('length') ?? '', false),
        (tr('الأفراد'), d.n('max_guest') != null ? trf('حتى {0}', [d.n('max_guest')]) : '', false),
        (tr('كابينة'), '${d.n('cabin') ?? ''}', false),
        (tr('السرعة'), d.s('speed') ?? '', false),
      ],
      mapTitle: tr('المارينا'),
      booking: [
        SgH2(tr('احجز المركب')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (canDay)
              Row(children: [
                Expanded(child: SgChip(trf('بالساعة · {0}', [sgMoney(pH)]), active: !mode, softActive: true, height: 44, onTap: () => setState(() => byDay = false))),
                const SizedBox(width: 8),
                Expanded(child: SgChip(trf('باليوم · {0}', [sgMoney(pD)]), active: mode, softActive: true, height: 44, onTap: () => setState(() => byDay = true))),
              ]),
            SgSecTitle(tr('عدد الأفراد'), trailing: maxGuests > 0 ? trf('المركب بتاخد لحد {0}', [maxGuests]) : null),
            SgCountRow(
                title: trf('{0} فرد', [guests]),
                value: guests,
                min: 1,
                max: maxGuests > 0 ? maxGuests : 50,
                onChanged: (v) => setState(() => guests = v)),
            SgSecTitle(tr('اليوم')),
            SgDayStrip(type: 'boat', id: d.id, selected: day, onSelect: (v) => setState(() => day = v)),
            if (!mode) ...[
              SgSecTitle(tr('بداية الرحلة')),
              SgValueField(
                label: trf('الرجوع حوالي {0}', [_hhmm(_min(start, 600) + hours * 60)]),
                value: start,
                icon: Icons.schedule_rounded,
                trailing: const Icon(Icons.keyboard_arrow_down_rounded, color: SG.muted),
                onTap: () => _pickTime(slots),
              ),
              SgSecTitle(tr('عدد الساعات'), trailing: tr('أقل حاجة ساعتين')),
              SgCountRow(title: trf('{0} ساعات', [hours]), value: hours, min: 2, max: 12, onChanged: (v) => setState(() => hours = v)),
            ] else ...[
              SgSecTitle(tr('عدد الأيام')),
              SgCountRow(title: trf('{0} يوم', [days]), value: days, min: 1, max: 14, onChanged: (v) => setState(() => days = v)),
            ],
            if (d.extraPrices.isNotEmpty) ...[
              SgSecTitle(tr('إضافات')),
              SgExtras(
                  extras: d.extraPrices,
                  selected: extras,
                  people: guests,
                  counts: extraCounts,
                  onCounts: (c) => setState(() => extraCounts = c),
                  onChanged: (s) => setState(() => extras = s)),
            ],
          ]),
        ),
      ],
      bottomBar: SgBottomBar(
        caption: trf('{0}{1}', [mode ? trf('{0} يوم', [days]) : trf('{0} ساعات', [hours]), day != null ? ' · ${sgDateShort(day!)}' : '']),
        price: sgMoney(total),
        cta: tr('احجز المركب'),
        loading: busy,
        onPressed: day == null
            ? null
            : () async {
                setState(() => busy = true);
                await sgAddToCart(context, ref, {
                  'service_id': d.id,
                  'service_type': 'boat',
                  'start_date': sgDate(day!),
                  if (!mode) 'start_time': start,
                  if (!mode) 'hour': hours else 'day': days,
                  'number': 1,
                  'guests': guests,
                  if (d.extraPrices.isNotEmpty) 'extra_price': SgExtras.payload(d.extraPrices, extras, people: guests, counts: extraCounts),
                });
                if (mounted) setState(() => busy = false);
              },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Car (AppCars detail) — fixed-price transfer route or daily rental
// ---------------------------------------------------------------------------
class _CarDetail extends ConsumerStatefulWidget {
  final SgDetail d;
  const _CarDetail(this.d);
  @override
  ConsumerState<_CarDetail> createState() => _CarDetailState();
}

class _CarDetailState extends ConsumerState<_CarDetail> {
  late final routes = sgList(widget.d.j['trip_routes']);
  late bool trip = routes.isNotEmpty;
  int? routeId;
  DateTime? date;
  DateTimeRange? range;
  int number = 1;
  final pickUp = TextEditingController();
  final dropOff = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    pickUp.dispose();
    dropOff.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final route = routes.where((r) => sgInt(r['id']) == routeId).firstOrNull;
    final days = range == null ? 0 : range!.end.difference(range!.start).inDays + 1;
    final total = trip ? (sgNum(route?['price']) ?? 0) * number : (d.finalPrice ?? 0) * days * number;
    final ready = trip ? (route != null && date != null) : range != null;
    return SgDetailPage(
      d: d,
      mood: SgMood.sunset,
      aboutTitle: tr('عن العربية'),
      tags: [SgPill(tr('سيارة بسواق'), bg: SG.surface)],
      facts: [
        (tr('الركاب'), '${d.n('passenger') ?? ''}', false),
        (tr('الشنط'), '${d.n('baggage') ?? ''}', false),
        (tr('الفتيس'), d.s('gear') == null ? '' : (d.s('gear') == 'Auto' ? tr('أوتوماتيك') : tr('مانيوال')), false),
        (tr('السعر'), tr('نهائي من غير مفاجآت'), true),
      ],
      booking: [
        SgH2(tr('احجز')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (routes.isNotEmpty)
              Row(children: [
                Expanded(child: SgChip(tr('ترانسفير بسعر ثابت'), active: trip, softActive: true, height: 44, onTap: () => setState(() => trip = true))),
                const SizedBox(width: 8),
                Expanded(child: SgChip(tr('إيجار باليوم'), active: !trip, softActive: true, height: 44, onTap: () => setState(() => trip = false))),
              ]),
            if (trip) ...[
              SgSecTitle(tr('المشوار')),
              for (final r in routes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SgSelectTile(
                    selected: routeId == sgInt(r['id']),
                    onTap: () => setState(() => routeId = sgInt(r['id'])),
                    child: Row(children: [
                      Expanded(child: Text('${sgStr(r['from'])} $sgArrow ${sgStr(r['to'])}', style: SG.body(14, weight: FontWeight.w700))),
                      Text(sgMoney(sgNum(r['price'])), style: SG.display(15)),
                    ]),
                  ),
                ),
              const SizedBox(height: 6),
              SgValueField(
                label: tr('التاريخ'),
                value: date == null ? tr('اختار اليوم') : sgDateLabel(date!),
                icon: Icons.event_rounded,
                onTap: () async {
                  final v = await sgPickDate(context, initial: date);
                  if (v != null) setState(() => date = v);
                },
              ),
            ] else ...[
              SgSecTitle(tr('المدة')),
              SgValueField(
                label: tr('الاستلام والتسليم'),
                value: range == null ? tr('اختار الأيام') : trf('{0} ← {1} · {2} يوم', [sgDateShort(range!.start), sgDateShort(range!.end), days]),
                icon: Icons.date_range_rounded,
                onTap: () async {
                  final v = await sgPickRange(context, initial: range);
                  if (v != null) setState(() => range = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(controller: pickUp, decoration: InputDecoration(hintText: tr('مكان الاستلام (فندقك / المطار)'))),
              const SizedBox(height: 10),
              TextField(controller: dropOff, decoration: InputDecoration(hintText: tr('مكان التسليم'))),
            ],
            if (sgInt(d.n('number'), 1) > 1)
              SgCountRow(title: tr('عدد العربيات'), value: number, min: 1, max: sgInt(d.n('number'), 1), onChanged: (v) => setState(() => number = v)),
            const SizedBox(height: 14),
            for (final t in [
              tr('السواق مستنيك في الوصول بلافتة باسمك'),
              tr('بنتابع رحلتك لو اتأخرت'),
              tr('السعر نهائي من غير مفاجآت'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: SgCheckLine(t),
              ),
          ]),
        ),
      ],
      bottomBar: SgBottomBar(
        caption: trip ? (route == null ? tr('اختار المشوار') : tr('مشوار واحد')) : (days > 0 ? trf('{0} يوم', [days]) : tr('اختار الأيام')),
        price: ready ? sgMoney(total) : trf('{0}{1}', [sgMoney(trip ? sgNum(routes.firstOrNull?['price']) : d.finalPrice), trip ? '' : tr(' / لليوم')]),
        cta: tr('احجز'),
        loading: busy,
        onPressed: !ready
            ? null
            : () async {
                setState(() => busy = true);
                final body = <String, dynamic>{'service_id': d.id, 'service_type': 'car', 'number': number};
                if (trip) {
                  body.addAll({'booking_type': 'trip', 'trip_route_id': routeId, 'start_date': sgDate(date!), 'end_date': sgDate(date!)});
                } else {
                  body.addAll({
                    'start_date': sgDate(range!.start),
                    'end_date': sgDate(range!.end),
                    'pick_up': pickUp.text.trim(),
                    'drop_off': dropOff.text.trim(),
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
// Event + Museum (AppEventDetail / AppMuseumDetail) — day + ticket steppers
// ---------------------------------------------------------------------------
class _TicketDetail extends ConsumerStatefulWidget {
  final SgDetail d;
  const _TicketDetail(this.d);
  @override
  ConsumerState<_TicketDetail> createState() => _TicketDetailState();
}

class _TicketDetailState extends ConsumerState<_TicketDetail> {
  DateTime? day;
  final counts = <int, int>{};
  int? guideId;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    day = widget.d.type == 'event' ? DateTime(now.year, now.month, now.day) : now.add(const Duration(days: 1));
    if (widget.d.ticketTypes.isNotEmpty) counts[0] = widget.d.type == 'event' ? 2 : 1;
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final isEvent = d.type == 'event';
    final avail = ref.watch(sgAvailabilityProvider((d.type, d.id, 15))).value;
    final dayTickets = sgList(avail?[day == null ? '' : sgDate(day!)]?.raw['ticket_types']);
    final tickets = dayTickets.isNotEmpty ? dayTickets : d.ticketTypes;
    num total = 0;
    var n = 0;
    for (var i = 0; i < tickets.length; i++) {
      total += (sgNum(tickets[i]['price']) ?? 0) * (counts[i] ?? 0);
      n += counts[i] ?? 0;
    }
    final today = day != null && sgDate(day!) == sgDate(DateTime.now());
    final guides = sgList(d.j['available_guides']);
    return SgDetailPage(
      d: d,
      mood: isEvent ? SgMood.fire : SgMood.stone,
      aboutTitle: isEvent ? tr('عن الفعالية') : tr('عن المكان'),
      tags: [
        if (isEvent && today) SgSticker(tr('الليلة!'), purple: true),
        if (!isEvent && d.startTime != null) SgTag(trf('بيفتح {0}', [d.startTime])),
      ],
      facts: [
        (isEvent ? tr('الساعة') : tr('المواعيد'), d.startTime ?? '', false),
        (tr('المدة'), d.duration ?? '', false),
        (tr('المكان'), d.address ?? d.locationName ?? '', false),
        (tr('التذكرة'), tr('على الموبايل تكفي'), true),
      ],
      booking: [
        SgH2(tr('التذاكر')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(isEvent ? tr('اليوم') : tr('يوم الزيارة'), style: SG.body(13, weight: FontWeight.w700, color: SG.muted)),
            const SizedBox(height: 8),
            SgDayStrip(
              type: d.type,
              id: d.id,
              selected: day,
              includeToday: true,
              days: isEvent ? 7 : 14,
              onSelect: (v) => setState(() => day = v),
            ),
            const SizedBox(height: 12),
            if (tickets.isEmpty)
              Text(tr('التذاكر مش متاحة للحجز أونلاين دلوقتي.'), style: SG.body(14, color: SG.muted))
            else
              for (var i = 0; i < tickets.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    border: Border.all(color: (counts[i] ?? 0) > 0 ? SG.purple : SG.line),
                    borderRadius: BorderRadius.circular(18),
                    color: (counts[i] ?? 0) > 0 ? SG.purpleSoft : Colors.white,
                  ),
                  child: SgCountRow(
                    title: sgStr(tickets[i]['name']) ?? '',
                    subtitle: sgMoney(sgNum(tickets[i]['price'])),
                    value: counts[i] ?? 0,
                    max: sgInt(tickets[i]['max'] ?? tickets[i]['number'], 20).clamp(0, 50),
                    onChanged: (v) => setState(() => counts[i] = v),
                  ),
                ),
            if (!isEvent && sgBool(d.j['has_guide']) && guides.isNotEmpty) ...[
              SgSecTitle(tr('زوره مع مرشد مرخّص')),
              for (final g in guides)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SgSelectTile(
                    selected: guideId == sgInt(g['id']),
                    onTap: () => setState(() => guideId = guideId == sgInt(g['id']) ? null : sgInt(g['id'])),
                    child: Row(children: [
                      SgAvatar(url: sgStr(g['avatar_url']), size: 40),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(sgStr(g['name']) ?? '', style: SG.body(14, weight: FontWeight.w700)),
                          if (sgStr(g['display_price_per_hour']) != null)
                            Text(trf('{0} / ساعة', [sgStr(g['display_price_per_hour'])]), style: SG.body(12, color: SG.muted)),
                        ]),
                      ),
                    ]),
                  ),
                ),
            ],
          ]),
        ),
      ],
      bottomBar: SgBottomBar(
        caption: trf('{0} تذاكر', [n]),
        price: n == 0 ? '—' : sgMoney(total),
        cta: tr('احجز التذاكر'),
        loading: busy,
        onPressed: n == 0 || day == null
            ? null
            : () async {
                setState(() => busy = true);
                await sgAddToCart(context, ref, {
                  'service_id': d.id,
                  'service_type': d.type,
                  'start_date': sgDate(day!),
                  'ticket_types': [
                    for (var i = 0; i < tickets.length; i++) {...tickets[i], 'number': counts[i] ?? 0},
                  ],
                  if (guideId != null) 'guide_profile_id': guideId,
                });
                if (mounted) setState(() => busy = false);
              },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Visa service detail
// ---------------------------------------------------------------------------
class _VisaDetail extends ConsumerStatefulWidget {
  final SgDetail d;
  const _VisaDetail(this.d);
  @override
  ConsumerState<_VisaDetail> createState() => _VisaDetailState();
}

class _VisaDetailState extends ConsumerState<_VisaDetail> {
  int guests = 1;
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    return SgDetailPage(
      d: d,
      mood: SgMood.studio,
      aboutTitle: tr('تفاصيل التأشيرة'),
      booking: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: SgCountRow(title: tr('عدد المسافرين'), value: guests, min: 1, max: 20, onChanged: (v) => setState(() => guests = v)),
        ),
      ],
      bottomBar: SgBottomBar(
        price: sgMoney((d.finalPrice ?? 0) * guests),
        caption: trf('{0} مسافر', [guests]),
        cta: tr('قدّم دلوقتي'),
        loading: busy,
        onPressed: () async {
          setState(() => busy = true);
          await sgAddToCart(context, ref, {'service_id': d.id, 'service_type': 'visa', 'guests': guests});
          if (mounted) setState(() => busy = false);
        },
      ),
    );
  }
}
