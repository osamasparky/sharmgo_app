import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:go_router/go_router.dart';

import '../data/sg_api.dart';
import '../data/sg_guest_cart.dart';
import '../data/sg_models.dart';
import '../i18n/sg_i18n.dart';
import '../theme/sg_theme.dart';
import 'sg_widgets.dart';

/// Section title inside booking forms (`.sec-title`).
class SgSecTitle extends StatelessWidget {
  final String text;
  final String? trailing;
  const SgSecTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 12),
        child: Row(children: [
          Expanded(child: Text(text, style: SG.display(18))),
          if (trailing != null) Text(trailing!, style: SG.body(12, color: SG.muted)),
        ]),
      );
}

/// Day info parsed from `/{type}/availability/{id}`.
class SgDayAvail {
  final DateTime day;
  final bool active;
  final num? price;
  final int? left;
  final Map<String, dynamic> raw;
  SgDayAvail(this.day, this.active, this.price, this.left, this.raw);
}

final sgAvailabilityProvider =
    FutureProvider.autoDispose.family<Map<String, SgDayAvail>, (String, int, int)>((ref, k) async {
  final (type, id, days) = k;
  final start = DateTime.now();
  final end = start.add(Duration(days: days));
  final m = await ref.watch(sgApiProvider).availability(type, id, {'start': sgDate(start), 'end': sgDate(end)});
  final out = <String, SgDayAvail>{};
  for (final e in sgList(m['data'])) {
    final d = DateTime.tryParse(sgStr(e['start']) ?? '');
    if (d == null) continue;
    out[sgDate(d)] = SgDayAvail(
      d,
      sgBool(e['active']),
      sgNum(e['price']),
      sgNum(e['max_guests'] ?? e['number'])?.toInt(),
      e,
    );
  }
  return out;
});

List<String> get _weekdays => [tr('الاتنين'), tr('التلات'), tr('الأربع'), tr('الخميس'), tr('الجمعة'), tr('السبت'), tr('الحد')];

/// Horizontal day picker ("بكرة · الأربعاء …") with availability state.
class SgDayStrip extends ConsumerWidget {
  final String type;
  final int id;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;
  final int days;
  final bool dark;
  final bool includeToday;
  const SgDayStrip(
      {super.key,
      required this.type,
      required this.id,
      required this.selected,
      required this.onSelect,
      this.days = 14,
      this.dark = false,
      this.includeToday = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avail = id > 0 ? ref.watch(sgAvailabilityProvider((type, id, days + 1))).value : null;
    final today = DateTime.now();
    final base = DateTime(today.year, today.month, today.day);
    final list = [for (var i = includeToday ? 0 : 1; i <= days; i++) base.add(Duration(days: i))];
    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final d = list[i];
          final a = avail?[sgDate(d)];
          final enabled = avail == null || a == null || a.active;
          final sel = selected != null && sgDate(selected!) == sgDate(d);
          final label = d.difference(base).inDays == 0
              ? tr('النهارده')
              : d.difference(base).inDays == 1
                  ? tr('بكرة')
                  : _weekdays[d.weekday - 1];
          final sub = !enabled
              ? tr('مقفول')
              : (a?.left != null && a!.left! > 0 && a.left! <= 5)
                  ? trf('آخر {0}', [a.left])
                  : tr('متاح');
          final fg = dark ? Colors.white : SG.navy;
          return Opacity(
            opacity: enabled ? 1 : .4,
            child: Material(
              color: sel ? (dark ? SG.purple : SG.purpleSoft) : (dark ? SG.navy2 : Colors.white),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: sel ? SG.purple : (dark ? const Color(0x33FFFFFF) : SG.line), width: sel ? 2 : 1),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: enabled ? () => onSelect(d) : null,
                child: SizedBox(
                  width: 68,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(label,
                        style: SG.body(12,
                            weight: sel ? FontWeight.w700 : FontWeight.w500,
                            color: sel ? (dark ? Colors.white : SG.purple) : (dark ? SG.onDark : SG.muted),
                            height: 1.2)),
                    Text('${d.day}', style: SG.display(20, color: sel && !dark ? SG.purple : fg, height: 1.25)),
                    Text(sub,
                        style: SG.body(10,
                            color: sel ? (dark ? Colors.white : SG.purple) : (dark ? SG.onDark : SG.muted), height: 1.2)),
                  ]),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Row with label/sub and a stepper (people, tickets, rooms).
class SgCountRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  const SgCountRow(
      {super.key, required this.title, this.subtitle, required this.value, required this.onChanged, this.min = 0, this.max = 50});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: SG.body(15, weight: FontWeight.w700, height: 1.3)),
              if (subtitle != null) Text(subtitle!, style: SG.body(12, color: SG.muted, height: 1.3)),
            ]),
          ),
          SgStepper(value: value, min: min, max: max, onChanged: onChanged),
        ]),
      );
}

/// Extra services checklist (`extra_price[]`). Returns selected indexes.
class SgExtras extends StatelessWidget {
  final List<Map<String, dynamic>> extras;
  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;

  /// People in the booking. Per-person extras start at everyone; the customer can lower it.
  final int people;

  /// Chosen head-count per extra index (missing = everyone).
  final Map<int, int> counts;
  final ValueChanged<Map<int, int>>? onCounts;
  const SgExtras(
      {super.key,
      required this.extras,
      required this.selected,
      required this.onChanged,
      this.people = 1,
      this.counts = const {},
      this.onCounts});

  /// Per-person extra: new flag `per_person` ("on"/1) or the legacy boat type "per_person".
  static bool isPerPerson(Map<String, dynamic> e) {
    if (sgStr(e['type']) == 'per_person') return true;
    final v = e['per_person'];
    return v == true || v == 1 || v == '1' || v == 'on';
  }

  /// How many people extra [i] is for (1..people, default everyone).
  static int personsFor(int i, Map<int, int> counts, int people) {
    final p = people < 1 ? 1 : people;
    final c = counts[i];
    if (c == null || c < 1) return p;
    return c > p ? p : c;
  }

  static String unitOf(Map<String, dynamic> e) {
    if (isPerPerson(e)) return tr(' / للفرد');
    switch (sgStr(e['type'])) {
      case 'per_day':
        return tr(' / لليوم');
      case 'per_hour':
        return tr(' / للساعة');
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < extras.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: selected.contains(i) ? SG.purpleSoft : Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(color: selected.contains(i) ? SG.purple : SG.line)),
              child: Column(children: [
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    final s = {...selected};
                    if (s.contains(i)) {
                      s.remove(i);
                    } else {
                      s.add(i);
                    }
                    // Re-ticking starts again from everyone.
                    if (counts.containsKey(i) && onCounts != null) onCounts!({...counts}..remove(i));
                    onChanged(s);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(children: [
                      Icon(selected.contains(i) ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                          color: selected.contains(i) ? SG.purple : SG.muted),
                      const SizedBox(width: 10),
                      Expanded(child: Text(sgStr(extras[i]['name']) ?? '', style: SG.body(14, weight: FontWeight.w600))),
                      Text('+ ${sgMoney(sgNum(extras[i]['price']), free: false)}${unitOf(extras[i])}',
                          style: SG.body(13, color: SG.muted)),
                    ]),
                  ),
                ),
                if (selected.contains(i) && isPerPerson(extras[i]) && people > 1 && onCounts != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tr('لكام فرد؟'), style: SG.body(13, weight: FontWeight.w700)),
                          Text(trf('من {0} · {1}', [people, sgMoney((sgNum(extras[i]['price']) ?? 0) * personsFor(i, counts, people), free: false)]),
                              style: SG.body(12, color: SG.muted)),
                        ]),
                      ),
                      _MiniStep(
                        value: personsFor(i, counts, people),
                        min: 1,
                        max: people,
                        onChanged: (v) => onCounts!({...counts, i: v}),
                      ),
                    ]),
                  ),
              ]),
            ),
          ),
      ]);

  /// Request payload: the full list with `enable` flags, as the website sends it.
  /// Per-person extras carry `number` = how many people they are for.
  static List<Map<String, dynamic>> payload(List<Map<String, dynamic>> extras, Set<int> selected,
          {int people = 1, Map<int, int> counts = const {}}) =>
      [
        for (var i = 0; i < extras.length; i++)
          {
            ...extras[i],
            'enable': selected.contains(i) ? 1 : 0,
            if (selected.contains(i) && isPerPerson(extras[i])) 'number': personsFor(i, counts, people),
          },
      ];

  /// Rough client-side estimate (server recalculates the real total).
  static num estimate(List<Map<String, dynamic>> extras, Set<int> selected,
      {int people = 1, int days = 1, int hours = 1, Map<int, int> counts = const {}}) {
    num t = 0;
    for (final i in selected) {
      final e = extras[i];
      final p = sgNum(e['price']) ?? 0;
      num line;
      switch (sgStr(e['type'])) {
        case 'per_day':
          line = p * days;
          break;
        case 'per_hour':
          line = p * hours;
          break;
        default:
          line = p;
      }
      if (isPerPerson(e)) line *= personsFor(i, counts, people);
      t += line;
    }
    return t;
  }
}

class _MiniStep extends StatelessWidget {
  final int value, min, max;
  final ValueChanged<int> onChanged;
  const _MiniStep({required this.value, required this.min, required this.max, required this.onChanged});

  Widget _btn(IconData icon, bool on, VoidCallback tap) => InkResponse(
        onTap: on ? tap : null,
        radius: 22,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            border: Border.all(color: on ? SG.purple : SG.line),
          ),
          child: Icon(icon, size: 18, color: on ? SG.purple : SG.muted),
        ),
      );

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        _btn(Icons.remove_rounded, value > min, () => onChanged(value - 1)),
        SizedBox(width: 34, child: Text('$value', textAlign: TextAlign.center, style: SG.body(16, weight: FontWeight.w800))),
        _btn(Icons.add_rounded, value < max, () => onChanged(value + 1)),
      ]);
}

/// Summary box (lines + free-cancel + total).
class SgSummary extends StatelessWidget {
  final List<(String, String)> lines;
  final String total;
  final String? note;
  final String totalLabel;
  const SgSummary({super.key, required this.lines, required this.total, this.note, this.totalLabel = 'الإجمالي'});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 20),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: SG.surface, borderRadius: BorderRadius.circular(22)),
        child: Column(children: [
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Expanded(child: Text(l.$1, style: SG.body(14, color: SG.text2))),
                Text(l.$2, style: SG.body(14, weight: FontWeight.w600)),
              ]),
            ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Expanded(child: Text(note!, style: SG.body(14, weight: FontWeight.w700, color: SG.tealDark))),
                const Icon(Icons.check_rounded, color: SG.tealDark, size: 18),
              ]),
            ),
          const Divider(height: 18),
          Row(children: [
            Expanded(child: Text(tr(totalLabel), style: SG.display(17))),
            Text(total, style: SG.display(17)),
          ]),
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(tr('السعر النهائي بيتحسب على السيرفر عند الإضافة للسلة.'), style: SG.body(11, color: SG.muted)),
          ),
        ]),
      );
}

/// Adds a draft booking to the unified cart. Handles login + errors + navigation.
/// [then]: 'cart' (default) or 'pay'.
Future<bool> sgAddToCart(BuildContext context, WidgetRef ref, Map<String, dynamic> body, {String then = 'cart'}) async {
  if (!ref.read(sgIsAuthed)) {
    // Guests fill the cart on the phone; signing in comes at checkout.
    await ref.read(sgGuestCartProvider.notifier).add(body);
    if (!context.mounted) return true;
    sgToast(context, tr('اتضاف لسلة رحلاتك'));
    if (then != 'stay') context.go('/cart');
    return true;
  }
  try {
    final res = await ref.read(sgApiProvider).addToCart(body);
    ref.invalidate(sgCartProvider);
    if (!context.mounted) return true;
    sgToast(context, sgStr(res['message']) ?? tr('اتضاف لسلة رحلاتك ✓'));
    if (then == 'stay') return true;
    context.push(then == 'pay' ? '/payment' : '/cart');
    return true;
  } on SgApiException catch (e) {
    if (context.mounted) sgToast(context, e.message, error: true);
    return false;
  } catch (e) {
    if (context.mounted) sgToast(context, e.toString(), error: true);
    return false;
  }
}

/// After sign-in: moves the guest cart into the account cart.
Future<void> sgSyncGuestCart(BuildContext context, WidgetRef ref) async {
  if (ref.read(sgGuestCartProvider).isEmpty) return;
  final errors = await ref.read(sgGuestCartProvider.notifier).sync(ref.read(sgApiProvider));
  ref.invalidate(sgCartProvider);
  if (!context.mounted) return;
  if (errors.isNotEmpty) {
    sgToast(context, trf('حاجة من سلتك مش متاحة: {0}', [errors.first]), error: true);
  } else if (ref.read(sgGuestCartProvider).isEmpty) {
    sgToast(context, tr('نقلنا سلتك لحسابك'));
  }
}

/// Simple range picker in brand colors.
Future<DateTimeRange?> sgPickRange(BuildContext context, {DateTimeRange? initial, String? help}) {
  final now = DateTime.now();
  return showDateRangePicker(
    context: context,
    firstDate: DateTime(now.year, now.month, now.day),
    lastDate: now.add(const Duration(days: 365)),
    initialDateRange: initial,
    helpText: help ?? tr('اختار المعاد'),
    saveText: tr('تمام'),
    builder: (ctx, child) => Theme(
      data: Theme.of(ctx).copyWith(colorScheme: Theme.of(ctx).colorScheme.copyWith(primary: SG.purple, onPrimary: Colors.white)),
      child: child!,
    ),
  );
}

Future<DateTime?> sgPickDate(BuildContext context, {DateTime? initial}) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    firstDate: DateTime(now.year, now.month, now.day),
    lastDate: now.add(const Duration(days: 365)),
    initialDate: initial ?? now.add(const Duration(days: 1)),
    builder: (ctx, child) => Theme(
      data: Theme.of(ctx).copyWith(colorScheme: Theme.of(ctx).colorScheme.copyWith(primary: SG.purple, onPrimary: Colors.white)),
      child: child!,
    ),
  );
}

/// Tappable field showing a value (dates, guests) on surface background.
class SgValueField extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;
  final Widget? trailing;
  const SgValueField({super.key, required this.label, required this.value, required this.icon, required this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) => Material(
        color: SG.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              Icon(icon, size: 20, color: SG.purple),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: SG.body(12, weight: FontWeight.w600, color: SG.muted, height: 1.3)),
                  Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(15, weight: FontWeight.w700, height: 1.3)),
                ]),
              ),
              if (trailing != null) trailing!,
            ]),
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// Stay search (AppHotels header) — shared by the hotels/apartments lists and
// the hotel/apartment detail pages so the chosen dates carry through.
// ---------------------------------------------------------------------------

class SgStay {
  final DateTimeRange range;
  final int adults;
  final int children;
  final int rooms;
  const SgStay(this.range, {this.adults = 2, this.children = 0, this.rooms = 1});

  factory SgStay.initial() {
    final d = DateUtils.dateOnly(DateTime.now());
    return SgStay(DateTimeRange(start: d.add(const Duration(days: 1)), end: d.add(const Duration(days: 4))));
  }

  int get nights => range.end.difference(range.start).inDays.clamp(1, 90);

  SgStay copyWith({DateTimeRange? range, int? adults, int? children, int? rooms}) =>
      SgStay(range ?? this.range, adults: adults ?? this.adults, children: children ?? this.children, rooms: rooms ?? this.rooms);
}

final sgStayProvider = StateProvider<SgStay>((ref) => SgStay.initial());

String sgNightsLabel(int n) => n == 1 ? tr('ليلة واحدة') : (n == 2 ? tr('ليلتين') : trf('{0} ليالي', [n]));

String sgStayGuests(SgStay s) => [
      trf('{0} بالغين', [s.adults]),
      if (s.children > 0) trf('{0} أطفال', [s.children]),
      s.rooms == 1 ? tr('غرفة') : trf('{0} غرف', [s.rooms]),
    ].join(' · ');

/// Dates + guests sheet. Returns true when the stay changed.
Future<bool> sgEditStay(BuildContext context, WidgetRef ref, {bool withRooms = true}) async {
  var s = ref.read(sgStayProvider);
  final ok = await sgSheet<bool>(context,
      title: tr('تفاصيل الإقامة'),
      builder: (ctx) => StatefulBuilder(
            builder: (ctx, set) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SgValueField(
                  label: '${sgDateShort(s.range.start)} $sgArrow ${sgDateShort(s.range.end)}',
                  value: sgNightsLabel(s.nights),
                  icon: Icons.calendar_month_rounded,
                  onTap: () async {
                    final r = await sgPickRange(ctx, initial: s.range, help: tr('الوصول والمغادرة'));
                    if (r != null) set(() => s = s.copyWith(range: r));
                  },
                ),
                const SizedBox(height: 8),
                SgCountRow(title: tr('بالغين'), value: s.adults, min: 1, max: 20, onChanged: (v) => set(() => s = s.copyWith(adults: v))),
                SgCountRow(title: tr('أطفال'), value: s.children, max: 10, onChanged: (v) => set(() => s = s.copyWith(children: v))),
                if (withRooms)
                  SgCountRow(title: tr('غرف'), value: s.rooms, min: 1, max: 9, onChanged: (v) => set(() => s = s.copyWith(rooms: v))),
                const SizedBox(height: 12),
                SgButton(tr('تمام'), onPressed: () => Navigator.pop(ctx, true)),
              ]),
            ),
          ));
  if (ok == true) {
    ref.read(sgStayProvider.notifier).state = s;
    return true;
  }
  return false;
}

/// The "3 ليالي · 2 بالغين · غرفة / الوصول … · المغادرة …  تعديل" card.
class SgStayBar extends ConsumerWidget {
  final bool withRooms;
  const SgStayBar({super.key, this.withRooms = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sgStayProvider);
    return Material(
      color: SG.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => sgEditStay(context, ref, withRooms: withRooms),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: SG.purpleSoft, borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.calendar_month_rounded, color: SG.purple),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${sgNightsLabel(s.nights)} · ${sgStayGuests(withRooms ? s : s.copyWith(rooms: 1))}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(14, weight: FontWeight.w700)),
                Text(trf('الوصول {0} · المغادرة {1}', [sgDateShort(s.range.start), sgDateShort(s.range.end)]),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(12, color: SG.muted)),
              ]),
            ),
            Text(tr('تعديل'), style: SG.body(13, weight: FontWeight.w700, color: SG.purple)),
          ]),
        ),
      ),
    );
  }
}
