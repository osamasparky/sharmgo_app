import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/sg_api.dart';
import '../../data/sg_guest_cart.dart';
import '../../data/sg_models.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_booking.dart';
import '../../widgets/sg_cards.dart';
import '../../widgets/sg_widgets.dart';
import '../../i18n/sg_i18n.dart';

/// Trip basket step row (what's in the cart / what's missing).
List<(String, String, String, IconData)> get sgTripSteps => [
  ('flight', tr('طيران'), '/flights', Icons.flight_rounded),
  ('visa', tr('تأشيرة'), '/visa', Icons.badge_rounded),
  ('car', tr('ترانسفير'), '/cars', Icons.airport_shuttle_rounded),
  ('hotel', tr('إقامة'), '/hotels', Icons.hotel_rounded),
  ('tour', tr('رحلات'), '/tours', Icons.sailing_rounded),
];

String sgCartItemMeta(SgCartItem i) {
  final parts = <String>[];
  if (i.start != null) {
    parts.add(sgDateShort(i.start!));
    if (i.end != null && sgDate(i.end!) != sgDate(i.start!)) parts.add('$sgArrow ${sgDateShort(i.end!)}');
  }
  final m = i.meta;
  switch (i.type) {
    case 'hotel':
    case 'space':
      final n = i.end != null && i.start != null ? i.end!.difference(i.start!).inDays : 0;
      if (n > 0) parts.add(trf('{0} ليالي', [n]));
      break;
    case 'boat':
      if (sgStr(m['start_time']) != null) parts.add(sgStr(m['start_time'])!);
      if (sgInt(m['hour']) > 0) parts.add(trf('{0} ساعات', [sgInt(m['hour'])]));
      if (sgInt(m['day']) > 0) parts.add(trf('{0} يوم', [sgInt(m['day'])]));
      break;
    case 'car':
      if (sgStr(m['pick_up']) != null) parts.add('${sgStr(m['pick_up'])} $sgArrow ${sgStr(m['drop_off']) ?? ''}');
      break;
    case 'product':
      parts.add('× ${i.qty}');
      break;
  }
  if (i.guests > 0 && i.type != 'product') parts.add(trf('{0} أفراد', [i.guests]));
  return parts.join(' · ');
}

/// AppCart — the multi-service trip basket.
class SgCartScreen extends ConsumerWidget {
  const SgCartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authed = ref.watch(sgIsAuthed);
    final res = ref.watch(sgCartProvider);
    final cart = res.value;
    // Only services the dashboard has switched on.
    final modules = ref.watch(sgModulesProvider).value ?? sgTypeNames.keys.toSet();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: SG.purple,
          onRefresh: () async => ref.invalidate(sgCartProvider),
          child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            SgTopBar(
              title: tr('سلة رحلاتك'),
              showBack: context.canPop(),
              subtitle: cart == null || cart.count == 0 ? null : trf('{0} حجوزات{1}', [cart.count, _range(cart)]),
            ),
            if (!authed)
              ..._guest(context, ref)
            else if (ref.watch(sgGuestCartProvider).isNotEmpty)
              // Signed in, but some guest items didn't move yet (e.g. offline).
              ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(children: [for (final i in ref.watch(sgGuestCartProvider)) _GuestItemCard(i)]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: SgButton(tr('انقلها لسلتي'), onPressed: () => sgSyncGuestCart(context, ref)),
                ),
              ]
            else if (res.isLoading && cart == null)
              const SgLoading()
            else if (res.hasError)
              SgError(error: res.error, onRetry: () => ref.invalidate(sgCartProvider))
            else ...[
              _steps(context, cart!, modules),
              if (cart.items.isEmpty)
                SgEmpty(
                  icon: Icons.luggage_rounded,
                  title: tr('سلتك فاضية'),
                  message: tr('ابدأ برحلة أو فندق، وكل حاجة هتتجمع هنا.'),
                  action: tr('استكشف'),
                  onAction: () => context.go('/home'),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(children: [for (final i in cart.items) _ItemCard(i)]),
                ),
                _suggest(context, cart, modules),
                _totals(cart),
              ],
            ],
          ]),
        ),
      ),
      bottomNavigationBar: !authed
          ? (ref.watch(sgGuestCartProvider).isEmpty
              ? null
              : _bar(SgButton(tr('سجّل دخولك وكمّل الحجز'),
                  height: 56, fontSize: 17, onPressed: () => context.push('/login?redirect=/cart'))))
          : cart == null || cart.items.isEmpty
          ? null
          : Container(
              decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: SG.line))),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: SgButton(trf('ادفع مرة واحدة · {0}', [sgMoney(cart.total, free: false)]),
                      height: 56, fontSize: 17, onPressed: () => context.push('/payment')),
                ),
              ),
            ),
    );
  }

  Widget _bar(Widget child) => Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: SG.line))),
        child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 12), child: child)),
      );

  /// Guests: the cart lives on the phone until they sign in at checkout.
  List<Widget> _guest(BuildContext context, WidgetRef ref) {
    final items = ref.watch(sgGuestCartProvider);
    if (items.isEmpty) {
      return [
        SgEmpty(
          icon: Icons.luggage_rounded,
          title: tr('سلتك فاضية'),
          message: tr('جمّع الطيران والإقامة والرحلات وادفع مرة واحدة.'),
          action: tr('استكشف'),
          onAction: () => context.go('/home'),
        ),
      ];
    }
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: Column(children: [for (final i in items) _GuestItemCard(i)]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: SG.purpleSoft, borderRadius: BorderRadius.circular(22)),
          child: Row(children: [
            const Icon(Icons.lock_outline_rounded, color: SG.purple),
            const SizedBox(width: 12),
            Expanded(
              child: Text(tr('سجّل دخولك عشان تدفع. هننقل كل اللي في سلتك لحسابك، والسعر النهائي هيظهر قبل الدفع.'),
                  style: SG.body(13, color: SG.text2)),
            ),
          ]),
        ),
      ),
    ];
  }

  String _range(SgCart c) {
    final d = c.items.map((e) => e.start).whereType<DateTime>().toList()..sort();
    if (d.isEmpty) return '';
    return ' · ${sgDateShort(d.first)}${d.length > 1 ? ' – ${sgDateShort(d.last)}' : ''}';
  }

  Widget _steps(BuildContext context, SgCart cart, Set<String> modules) {
    final have = cart.items.map((e) => e.type == 'space' ? 'hotel' : e.type).toSet();
    final steps = sgTripSteps.where((s) => modules.contains(s.$1)).toList();
    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        children: [
          for (final s in steps)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 10),
              child: GestureDetector(
                onTap: have.contains(s.$1) ? null : () => context.push(s.$3),
                child: Column(children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: have.contains(s.$1) ? SG.purple : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: have.contains(s.$1) ? SG.purple : SG.line, width: 1.5),
                    ),
                    child: Icon(have.contains(s.$1) ? Icons.check_rounded : Icons.add_rounded,
                        color: have.contains(s.$1) ? Colors.white : SG.muted),
                  ),
                  const SizedBox(height: 4),
                  Text(s.$2, style: SG.body(12, weight: FontWeight.w700, color: have.contains(s.$1) ? SG.purple : SG.muted)),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  /// "Missing something?" card: the first switched-on service not yet in the cart.
  static List<(String, String, String, String)> get _suggestions => [
        ('visa', tr('ناقصك التأشيرة؟'), tr('لو جنسيتك محتاجة، قدّم من هنا في دقايق.'), '/visa'),
        ('car', tr('ناقصك ترانسفير؟'), tr('عربية تستناك في المطار وتوصلك لحد الفندق.'), '/cars'),
        ('hotel', tr('ناقصك إقامة؟'), tr('اختار فندقك وضيفه لنفس الرحلة.'), '/hotels'),
        ('tour', tr('ناقصك رحلة؟'), tr('سنوركل، سفاري، وأكتر في شرم.'), '/tours'),
        ('boat', tr('ناقصك مركب؟'), tr('يوم في البحر بمركب خاص ليك ولصحابك.'), '/boats'),
        ('event', tr('ناقصك فعالية؟'), tr('حفلات وعروض في الأيام اللي انت فيها.'), '/events'),
      ];

  Widget _suggest(BuildContext context, SgCart cart, Set<String> modules) {
    final have = cart.items.map((e) => e.type == 'space' ? 'hotel' : e.type).toSet();
    final s = _suggestions.where((x) => modules.contains(x.$1) && !have.contains(x.$1)).firstOrNull;
    if (s == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: SG.line, style: BorderStyle.solid),
          borderRadius: BorderRadius.circular(22),
          color: SG.tealSoft,
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.$2, style: SG.body(15, weight: FontWeight.w700)),
              Text(s.$3, style: SG.body(13, color: SG.text2)),
            ]),
          ),
          SgButton(tr('ضيف +'), kind: SgButtonKind.teal, expand: false, height: 42, fontSize: 14, onPressed: () => context.push(s.$4)),
        ]),
      ),
    );
  }

  Widget _totals(SgCart c) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: SG.surface, borderRadius: BorderRadius.circular(22)),
          child: Column(children: [
            Row(children: [
              Expanded(child: Text(trf('المجموع ({0} حجوزات)', [c.count]), style: SG.body(14, color: SG.text2))),
              Text(sgMoney(c.subtotal, free: false), style: SG.body(14, weight: FontWeight.w600)),
            ]),
            if (c.discount > 0) ...[
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: Text(tr('خصم'), style: SG.body(14, color: SG.tealDark, weight: FontWeight.w700))),
                Text('− ${sgMoney(c.discount)}', style: SG.body(14, color: SG.tealDark, weight: FontWeight.w700)),
              ]),
            ],
            const Divider(height: 20),
            Row(children: [
              Expanded(child: Text(tr('الإجمالي'), style: SG.display(17))),
              Text(sgMoney(c.total, free: false), style: SG.display(17)),
            ]),
            const SizedBox(height: 8),
            Text(tr('كل حجز ليه سياسة إلغاء خاصة بيه، هتلاقيها في تفاصيله.'), style: SG.body(12, color: SG.muted)),
          ]),
        ),
      );
}

class _ItemCard extends ConsumerStatefulWidget {
  final SgCartItem i;
  const _ItemCard(this.i);
  @override
  ConsumerState<_ItemCard> createState() => _ItemCardState();
}

class _ItemCardState extends ConsumerState<_ItemCard> {
  bool busy = false;

  Future<void> _remove() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('تشيله من السلة؟'), style: SG.display(18)),
        content: Text(widget.i.service?.title ?? '', style: SG.body(14)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('لا'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('شيله'), style: SG.body(14, weight: FontWeight.w700, color: SG.danger))),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => busy = true);
    try {
      await ref.read(sgApiProvider).removeCartItem(widget.i.id);
      ref.invalidate(sgCartProvider);
    } on SgApiException catch (e) {
      if (mounted) sgToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _qty(int q) async {
    setState(() => busy = true);
    try {
      await ref.read(sgApiProvider).updateCartItem(widget.i.id, q);
      ref.invalidate(sgCartProvider);
    } on SgApiException catch (e) {
      if (mounted) sgToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.i;
    final s = i.service;
    return Opacity(
      opacity: busy ? .5 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(border: Border.all(color: SG.line), borderRadius: BorderRadius.circular(22)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GestureDetector(
            onTap: () => context.push(sgItemPath(i.type, i.objectId)),
            child: SgImage(
                url: s?.image, mood: SgMoodGradient.forType(i.type, i.id), width: 76, height: 76, borderRadius: BorderRadius.circular(16)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sgTypeSingular[i.type] ?? i.type, style: SG.body(12, weight: FontWeight.w700, color: SG.purple, height: 1.3)),
              Text(s?.title ?? '#${i.code}', maxLines: 2, overflow: TextOverflow.ellipsis, style: SG.body(15, weight: FontWeight.w700, height: 1.35)),
              Text(sgCartItemMeta(i), style: SG.body(12, color: SG.muted)),
              const SizedBox(height: 6),
              Row(children: [
                Text(sgMoney(i.total, free: false), style: SG.display(16)),
                const Spacer(),
                if (i.type == 'product') SgStepper(value: i.qty, min: 0, max: 20, onChanged: busy ? (_) {} : _qty),
                IconButton(
                  tooltip: tr('شيل'),
                  onPressed: busy ? null : _remove,
                  icon: const Icon(Icons.delete_outline_rounded, color: SG.danger),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// One guest-cart item: photo and title from the service, dates and people
/// from the booking.
class _GuestItemCard extends ConsumerWidget {
  final SgGuestItem i;
  const _GuestItemCard(this.i);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(sgDetailProvider((i.type, i.id))).value;
    final meta = <String>[
      if (i.start != null) sgDateShort(i.start!),
      if (i.end != null && i.start != null && sgDate(i.end!) != sgDate(i.start!)) '$sgArrow ${sgDateShort(i.end!)}',
      if (i.type == 'product') '× ${i.qty}' else if (i.guests > 0) trf('{0} أفراد', [i.guests]),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SgCardBox(
        padding: const EdgeInsets.all(10),
        child: Row(children: [
          SgImage(url: d?.image, mood: SgMoodGradient.forType(i.type, 0), width: 84, height: 84, borderRadius: BorderRadius.circular(18)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sgTypeNames[i.type] ?? '', style: SG.body(12, weight: FontWeight.w700, color: SG.purple)),
              Text(d?.title ?? '…', maxLines: 2, overflow: TextOverflow.ellipsis, style: SG.body(15, weight: FontWeight.w700, height: 1.3)),
              if (meta.isNotEmpty) Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(12, color: SG.muted)),
              if (d?.finalPrice != null && d!.finalPrice! > 0)
                Text(trf('من {0}', [sgMoney(d.finalPrice)]), style: SG.body(13, weight: FontWeight.w700)),
            ]),
          ),
          IconButton(
            tooltip: tr('شيله'),
            icon: const Icon(Icons.delete_outline_rounded, color: SG.muted),
            onPressed: () => ref.read(sgGuestCartProvider.notifier).remove(i.key),
          ),
        ]),
      ),
    );
  }
}
