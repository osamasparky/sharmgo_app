import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/sg_api.dart';
import '../../data/sg_models.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_booking.dart';
import '../../widgets/sg_widgets.dart';
import '../../i18n/sg_i18n.dart';

/// AppCheckout — day, people (person types), extras, summary → pay / add to trip cart.
class SgTourCheckoutScreen extends ConsumerStatefulWidget {
  final int id;
  const SgTourCheckoutScreen({super.key, required this.id});
  @override
  ConsumerState<SgTourCheckoutScreen> createState() => _State();
}

class _State extends ConsumerState<SgTourCheckoutScreen> {
  DateTime? day = DateTime.now().add(const Duration(days: 1));
  final counts = <int, int>{};
  int guests = 2;
  Set<int> extras = {};
  bool busy = false;
  bool inited = false;
  Map<int, int> extraCounts = {};

  @override
  Widget build(BuildContext context) {
    final res = ref.watch(sgDetailProvider(('tour', widget.id)));
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: res.when(
          loading: () => const SgLoading(height: double.infinity),
          error: (e, _) => Column(children: [
            SgTopBar(title: tr('الحجز')),
            Expanded(child: Center(child: SgError(error: e, onRetry: () => ref.invalidate(sgDetailProvider(('tour', widget.id)))))),
          ]),
          data: _body,
        ),
      ),
      bottomNavigationBar: res.value == null ? null : _bar(res.value!),
    );
  }

  List<Map<String, dynamic>> _types(SgDetail d) => d.personTypes;

  void _init(SgDetail d) {
    if (inited) return;
    inited = true;
    final t = _types(d);
    for (var i = 0; i < t.length; i++) {
      final mn = sgInt(t[i]['min']);
      final mx = sgInt(t[i]['max'], 99);
      counts[i] = i == 0 ? (mx >= 2 ? 2 : 1).clamp(mn, mx) : mn;
    }
    final mn = d.n('min_people')?.toInt() ?? 1;
    if (guests < mn) guests = mn;
  }

  int _people(SgDetail d) {
    final t = _types(d);
    if (t.isEmpty) return guests;
    return counts.values.fold(0, (a, b) => a + b);
  }

  num _base(SgDetail d) {
    final t = _types(d);
    if (t.isEmpty) return (d.finalPrice ?? 0) * guests;
    num s = 0;
    for (var i = 0; i < t.length; i++) {
      s += (sgNum(t[i]['price']) ?? 0) * (counts[i] ?? 0);
    }
    return s;
  }

  num _total(SgDetail d) => _base(d) + SgExtras.estimate(d.extraPrices, extras, people: _people(d), counts: extraCounts);

  Widget _body(SgDetail d) {
    _init(d);
    final t = _types(d);
    final maxP = d.n('max_people')?.toInt() ?? 50;
    final lines = <(String, String)>[
      if (t.isEmpty) (trf('{0} أفراد × {1}', [guests, sgMoney(d.finalPrice)]), sgMoney(_base(d))),
      for (var i = 0; i < t.length; i++)
        if ((counts[i] ?? 0) > 0)
          ('${counts[i]} ${sgStr(t[i]['name'])} × ${sgMoney(sgNum(t[i]['price']))}', sgMoney((sgNum(t[i]['price']) ?? 0) * counts[i]!)),
      for (final i in extras) (sgStr(d.extraPrices[i]['name']) ?? '', '+'),
    ];
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      SgTopBar(title: tr('الحجز')),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: SG.surface, borderRadius: BorderRadius.circular(22)),
            child: Row(children: [
              SgImage(url: d.image, mood: SgMood.sea, width: 64, height: 64, borderRadius: BorderRadius.circular(16)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: SG.body(15, weight: FontWeight.w700, height: 1.35)),
                  Text([if (d.duration != null) d.duration!, if (d.locationName != null) d.locationName!].join(' · '),
                      style: SG.body(12, color: SG.muted)),
                ]),
              ),
            ]),
          ),
          SgSecTitle(tr('اليوم')),
          SgDayStrip(type: 'tour', id: d.id, selected: day, onSelect: (v) => setState(() => day = v)),
          SgSecTitle(tr('الأفراد')),
          if (t.isEmpty)
            SgCountRow(
              title: tr('الأفراد'),
              subtitle: trf('{0} للفرد', [sgMoney(d.finalPrice)]),
              value: guests,
              min: d.n('min_people')?.toInt() ?? 1,
              max: maxP,
              onChanged: (v) => setState(() => guests = v),
            )
          else
            for (var i = 0; i < t.length; i++)
              SgCountRow(
                title: sgStr(t[i]['name']) ?? '',
                subtitle: [if (sgStr(t[i]['desc']) != null) sgStr(t[i]['desc'])!, trf('{0} للفرد', [sgMoney(sgNum(t[i]['price']))])].join(' · '),
                value: counts[i] ?? 0,
                min: sgInt(t[i]['min']),
                max: sgInt(t[i]['max'], maxP),
                onChanged: (v) => setState(() => counts[i] = v),
              ),
          if (d.extraPrices.isNotEmpty) ...[
            SgSecTitle(tr('زوّد على رحلتك')),
            SgExtras(
                extras: d.extraPrices,
                selected: extras,
                people: _people(d),
                counts: extraCounts,
                onCounts: (c) => setState(() => extraCounts = c),
                onChanged: (s) => setState(() => extras = s)),
          ],
          SgSummary(lines: lines, total: sgMoney(_total(d))),
        ]),
      ),
    ]);
  }

  Map<String, dynamic> _payload(SgDetail d) {
    final t = _types(d);
    return {
      'service_id': d.id,
      'service_type': 'tour',
      'start_date': sgDate(day!),
      'guests': _people(d),
      if (t.isNotEmpty) 'person_types': [for (var i = 0; i < t.length; i++) {...t[i], 'number': counts[i] ?? 0}],
      if (d.extraPrices.isNotEmpty) 'extra_price': SgExtras.payload(d.extraPrices, extras, people: _people(d), counts: extraCounts),
    };
  }

  Widget _bar(SgDetail d) {
    final ok = day != null && _people(d) > 0;
    return Container(
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: SG.line))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SgButton(trf('ادفع {0}', [sgMoney(_total(d))]), loading: busy, height: 56, fontSize: 17, onPressed: !ok
                ? null
                : () async {
                    setState(() => busy = true);
                    await sgAddToCart(context, ref, _payload(d), then: 'pay');
                    if (mounted) setState(() => busy = false);
                  }),
            TextButton(
              onPressed: !ok || busy
                  ? null
                  : () async {
                      setState(() => busy = true);
                      await sgAddToCart(context, ref, _payload(d));
                      if (mounted) setState(() => busy = false);
                    },
              child: Text(tr('أو ضيفها لسلة رحلاتك وكمّل حجز')),
            ),
          ]),
        ),
      ),
    );
  }
}
