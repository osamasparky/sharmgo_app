import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/sg_api.dart';
import '../../data/sg_models.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_cards.dart';
import '../../widgets/sg_tickets.dart';
import '../../widgets/sg_widgets.dart';
import '../../i18n/sg_i18n.dart';
import 'sg_favorites_screen.dart';

/// AppTrips — upcoming as a day-by-day timeline, done, cancelled, favorites.
class SgTripsScreen extends ConsumerStatefulWidget {
  /// 3 = favorites (`/reservations?tab=fav`).
  final int initialTab;
  const SgTripsScreen({super.key, this.initialTab = 0});
  @override
  ConsumerState<SgTripsScreen> createState() => _State();
}

class _State extends ConsumerState<SgTripsScreen> {
  late int tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final authed = ref.watch(sgIsAuthed);
    final res = ref.watch(sgBookingsProvider);
    return RefreshIndicator(
      color: SG.purple,
      onRefresh: () async {
        ref.invalidate(sgBookingsProvider);
        ref.invalidate(sgWishlistProvider);
      },
      child: ListView(padding: EdgeInsets.fromLTRB(20, top + 16, 20, 32), children: [
        Text(tr('حجوزاتي'), style: SG.display(28)),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final t in [(0, tr('الجاية')), (1, tr('اللي خلصت')), (2, tr('الملغية'))])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: SgChip(t.$2, active: tab == t.$1, onTap: () => setState(() => tab = t.$1)),
              ),
            SgChip(tr('المفضلة'), icon: Icons.favorite_rounded, active: tab == 3, onTap: () => setState(() => tab = 3)),
          ]),
        ),
        const SizedBox(height: 18),
        if (tab == 3)
          const SgFavoritesBody()
        else if (!authed)
          SgEmpty(
            icon: Icons.confirmation_number_outlined,
            title: tr('سجّل دخولك عشان تشوف حجوزاتك'),
            action: tr('دخول'),
            onAction: () => context.push('/login?redirect=/reservations'),
          )
        else
          res.when(
            loading: () => const SgLoading(),
            error: (e, _) => SgError(error: e, onRetry: () => ref.invalidate(sgBookingsProvider)),
            data: (all) {
              final real = all.where((b) => b.status != 'draft').toList();
              final list = switch (tab) {
                0 => real.where((b) => !b.isCancelled && !b.isDone).toList(),
                1 => real.where((b) => b.isDone).toList(),
                _ => real.where((b) => b.isCancelled).toList(),
              };
              list.sort((a, b) => (a.start ?? DateTime(2100)).compareTo(b.start ?? DateTime(2100)));
              if (tab == 1 || tab == 2) list.setAll(0, list.reversed.toList());
              if (list.isEmpty) {
                return SgEmpty(
                  icon: Icons.luggage_rounded,
                  title: tab == 0 ? tr('مفيش حجوزات جاية') : (tab == 1 ? tr('لسه مخلصتش رحلات') : tr('مفيش حجوزات ملغية')),
                  message: tab == 0 ? tr('يلا نخطط لرحلتك الجاية في شرم.') : null,
                  action: tab == 0 ? tr('استكشف') : null,
                  onAction: () => context.go('/home'),
                );
              }
              if (tab != 0) return Column(children: [for (final b in list) _Row(b)]);
              // Shop orders have no date — keep them out of the trip timeline.
              final trips = list.where((b) => b.type != 'product').toList();
              final orders = list.where((b) => b.type == 'product').toList();
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (trips.isNotEmpty) _Upcoming(trips),
                if (orders.isNotEmpty) ...[
                  if (trips.isNotEmpty) const SizedBox(height: 18),
                  Row(children: [
                    Expanded(child: Text(tr('طلبات المتجر'), style: SG.display(21))),
                    GestureDetector(
                      onTap: () => context.push('/store'),
                      child: Text(tr('المتجر'), style: SG.body(14, weight: FontWeight.w700, color: SG.blue)),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  for (final b in orders) _Row(b),
                ],
              ]);
            },
          ),
      ]),
    );
  }
}

String _when(DateTime d) {
  final now = DateTime.now();
  final diff = DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  if (diff == 0) return tr('النهارده');
  if (diff == 1) return tr('بكرة');
  return sgDateLabel(d);
}

String _time(SgBooking b) {
  final t = sgStr(b.meta['start_time']);
  if (t != null) return t;
  if (b.start != null && (b.start!.hour != 0 || b.start!.minute != 0)) {
    return '${b.start!.hour.toString().padLeft(2, '0')}:${b.start!.minute.toString().padLeft(2, '0')}';
  }
  return '';
}

class _Upcoming extends StatelessWidget {
  final List<SgBooking> list;
  const _Upcoming(this.list);

  @override
  Widget build(BuildContext context) {
    final next = list.first;
    final days = <String, List<SgBooking>>{};
    for (final b in list) {
      days.putIfAbsent(b.start == null ? '—' : sgDate(b.start!), () => []).add(b);
    }
    final keys = days.keys.toList();
    final first = list.first.start, last = list.last.end ?? list.last.start;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Next booking — big card.
      SgImage(
        mood: SgMoodGradient.forType(next.type, 0),
        height: 210,
        darken: true,
        borderRadius: SG.signature(28, 90),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SgPill(trf('اللي جاي · {0}', [next.start == null ? '' : _when(next.start!)])),
            const Spacer(),
            Text(next.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: SG.display(21, color: Colors.white)),
            Text(
              [if (_time(next).isNotEmpty) _time(next), if (next.guests > 0) trf('{0} أفراد', [next.guests]), '#${next.code}'].join(' · '),
              style: SG.body(13, color: Colors.white),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: SgButton(tr('التذكرة'), icon: Icons.qr_code_rounded, height: 46, fontSize: 14, onPressed: () => _showTicket(context, next)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SgButton(tr('الاتجاهات'),
              kind: SgButtonKind.outline,
              icon: Icons.directions_rounded,
              height: 46,
              fontSize: 14,
              onPressed: () => context.push(sgItemPath(next.type, next.objectId))),
        ),
        const SizedBox(width: 8),
        SgIconButton(Icons.chat_rounded, tooltip: tr('كلّمنا'), onTap: () => launchUrl(Uri.parse('https://wa.me/201112527111'), mode: LaunchMode.externalApplication)),
      ]),
      const SizedBox(height: 28),
      Text(tr('رحلتك في شرم'), style: SG.display(21)),
      if (first != null)
        Text('${sgDateShort(first)}${last != null && sgDate(last) != sgDate(first) ? ' – ${sgDateShort(last)}' : ''}',
            style: SG.body(13, color: SG.muted)),
      const SizedBox(height: 14),
      for (var i = 0; i < keys.length; i++) ...[
        Text(trf('اليوم {0} · {1}', [i + 1, days[keys[i]]!.first.start == null ? '' : _when(days[keys[i]]!.first.start!)]),
            style: SG.body(13, weight: FontWeight.w800, color: SG.purple)),
        const SizedBox(height: 8),
        for (final b in days[keys[i]]!) _Row(b),
        const SizedBox(height: 8),
      ],
    ]);
  }
}

void _showTicket(BuildContext context, SgBooking b) {
  context.push('/booking/${b.code}');
}

class _Row extends StatelessWidget {
  final SgBooking b;
  const _Row(this.b);

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = b.isCancelled
        ? (SG.dangerSoft, SG.danger)
        : (const ['paid', 'completed', 'confirmed'].contains(b.status) ? (SG.tealSoft, SG.tealDark) : (SG.warningSoft, SG.warning));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SgCardBox(
        padding: const EdgeInsets.all(12),
        onTap: () => context.push('/booking/${b.code}'),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: SG.purpleSoft, borderRadius: BorderRadius.circular(14)),
            child: Icon(_icon(b.type), color: SG.purple),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(15, weight: FontWeight.w700, height: 1.35)),
              Text(
                [sgTypeSingular[b.type] ?? '', if (b.start != null) sgDateShort(b.start!), if (_time(b).isNotEmpty) _time(b)].join(' · '),
                style: SG.body(12, color: SG.muted),
              ),
            ]),
          ),
          SgTag(b.statusLabel, bg: bg, fg: fg),
        ]),
      ),
    );
  }

  IconData _icon(String t) => switch (t) {
        'hotel' => Icons.hotel_rounded,
        'space' => Icons.apartment_rounded,
        'boat' => Icons.directions_boat_filled_rounded,
        'car' => Icons.airport_shuttle_rounded,
        'event' => Icons.local_activity_rounded,
        'museum' => Icons.account_balance_rounded,
        'flight' => Icons.flight_rounded,
        'visa' => Icons.badge_rounded,
        'product' => Icons.shopping_bag_rounded,
        _ => Icons.sailing_rounded,
      };
}

/// One booking: `/booking/{code}` + QR.
class SgBookingDetailScreen extends ConsumerWidget {
  final String code;
  const SgBookingDetailScreen({super.key, required this.code});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(sgBookingsProvider).valueOrNull ?? const [];
    final b = all.where((e) => e.code == code).firstOrNull;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
          SgTopBar(title: tr('الحجز'), subtitle: '#$code'),
          if (b == null)
            const SgLoading()
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(b.title, style: SG.display(24)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, children: [SgTag(b.statusLabel), SgTag(sgTypeSingular[b.type] ?? '', bg: SG.surface, fg: SG.navy)]),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: SG.surface, borderRadius: BorderRadius.circular(22)),
                  child: Column(children: [
                    for (final r in [
                      (tr('اليوم'), b.start == null ? '—' : sgDateLabel(b.start!)),
                      if (b.end != null && b.start != null && sgDate(b.end!) != sgDate(b.start!)) (tr('إلى'), sgDateLabel(b.end!)),
                      if (_time(b).isNotEmpty) (tr('الساعة'), _time(b)),
                      if (b.guests > 0) (tr('الأفراد'), '${b.guests}'),
                      (tr('الإجمالي'), sgMoney(b.total, free: false)),
                      (tr('المدفوع'), sgMoney(const ['paid', 'completed'].contains(b.status) && b.paid == 0 ? b.total : b.paid, free: false)),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(children: [
                          Expanded(child: Text(r.$1, style: SG.body(14, color: SG.muted))),
                          Text(r.$2, style: SG.body(14, weight: FontWeight.w700)),
                        ]),
                      ),
                  ]),
                ),
                if (b.type != 'product')
                  Consumer(builder: (_, ref, __) {
                    final t = ref.watch(sgBookingTicketsProvider(b.id)).valueOrNull ?? const <SgTicket>[];
                    if (t.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(trf('التذاكر · {0}', [t.length]), style: SG.display(19)),
                        const SizedBox(height: 10),
                        SgTicketsPager(t),
                      ]),
                    );
                  }),
                if (b.type == 'product' && sgStr(b.raw['address']) != null) ...[
                  const SizedBox(height: 12),
                  SgCardBox(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      const Icon(Icons.delivery_dining_rounded, color: SG.purple),
                      const SizedBox(width: 10),
                      Expanded(child: Text(trf('التوصيل إلى: {0}', [sgStr(b.raw['address'])!]), style: SG.body(13, weight: FontWeight.w600))),
                    ]),
                  ),
                ],
                const SizedBox(height: 16),
                SgButton(tr('صفحة الخدمة'), kind: SgButtonKind.outline, onPressed: () => context.push(sgItemPath(b.type, b.objectId))),
                const SizedBox(height: 10),
                SgButton(tr('مساعدة على واتساب'),
                    kind: SgButtonKind.teal,
                    icon: Icons.chat_rounded,
                    onPressed: () => launchUrl(Uri.parse(trf('https://wa.me/201112527111?text={0}', [Uri.encodeComponent(trf('حجز رقم {0}', [code]))])),
                        mode: LaunchMode.externalApplication)),
              ]),
            ),
        ]),
      ),
    );
  }
}
