import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/sg_api.dart';
import '../../data/sg_models.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_tickets.dart';
import '../../widgets/sg_widgets.dart';
import 'sg_cart_screen.dart';
import '../../i18n/sg_i18n.dart';

final sgOrderProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, code) {
  return ref.watch(sgApiProvider).order(code);
});

/// AppTicket — success + QR (order code), calendar, share, upsell.
class SgTicketScreen extends ConsumerWidget {
  final String code;
  const SgTicketScreen({super.key, required this.code});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final res = ref.watch(sgOrderProvider(code));
    return Scaffold(
      body: SafeArea(
        child: res.when(
          loading: () => const SgLoading(height: double.infinity),
          error: (e, _) => Column(children: [
            SgTopBar(title: tr('الطلب'), trailing: const SizedBox(width: 44)),
            Expanded(child: Center(child: SgError(error: e, onRetry: () => ref.invalidate(sgOrderProvider(code))))),
          ]),
          data: (m) {
            final order = sgMap(m['order'] ?? sgMap(m['data'])['order']);
            final items = sgList(m['items'] ?? sgMap(m['data'])['items']).map(SgCartItem.fromJson).toList();
            final status = sgStr(order['status']) ?? '';
            final shopOnly = items.isNotEmpty && items.every((i) => i.type == 'product');
            final paidOk = const ['paid', 'completed', 'confirmed', 'processing'].contains(status) || sgNum(order['paid']) == sgNum(order['total']);
            return RefreshIndicator(
              color: SG.purple,
              onRefresh: () async {
                ref.invalidate(sgOrderProvider(code));
                ref.invalidate(sgOrderTicketsProvider(code));
              },
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SgIconButton(Icons.close_rounded, tooltip: tr('إغلاق'), onTap: () => context.go('/reservations')),
                ),
                const SizedBox(height: 8),
                if (paidOk) ...[
                  Text(shopOnly ? tr('طلبك اتسجل!') : tr('اتحجزت!'), textAlign: TextAlign.center, style: SG.display(32)),
                  const SizedBox(height: 4),
                  Text(shopOnly ? tr('المتجر هيتواصل معاك قبل التوصيل.') : tr('التفاصيل وصلتك على الإيميل.'),
                      textAlign: TextAlign.center, style: SG.body(15, color: SG.muted)),
                ] else ...[
                  Text(tr('مستنيين تأكيد الدفع'), textAlign: TextAlign.center, style: SG.display(26)),
                  const SizedBox(height: 4),
                  Text(sgStr(order['payment_error']) ?? tr('لو دفعت، اسحب لتحت عشان نحدّث الحالة.'),
                      textAlign: TextAlign.center, style: SG.body(14, color: SG.muted)),
                  const SizedBox(height: 8),
                  Center(child: SgTag(sgStr(order['status_text']) ?? status, bg: SG.warningSoft, fg: SG.warning)),
                ],
                const SizedBox(height: 20),
                _ticket(context, ref, items, order),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: SgButton(tr('أضف للتقويم'),
                        kind: SgButtonKind.outline,
                        icon: Icons.event_available_rounded,
                        height: 48,
                        fontSize: 14,
                        onPressed: items.isEmpty || items.first.start == null
                            ? null
                            : () {
                                final i = items.first;
                                Add2Calendar.addEvent2Cal(Event(
                                  title: i.service?.title ?? 'Sharm GO',
                                  location: i.service?.locationName ?? tr('شرم الشيخ'),
                                  description: 'Sharm GO · $code',
                                  startDate: i.start!,
                                  endDate: (i.end != null && i.end!.isAfter(i.start!)) ? i.end! : i.start!.add(const Duration(hours: 3)),
                                ));
                              }),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SgButton(tr('شارك التذكرة'),
                        kind: SgButtonKind.outline,
                        icon: Icons.ios_share_rounded,
                        height: 48,
                        fontSize: 14,
                        onPressed: () => SharePlus.instance.share(ShareParams(
                            text: trf('حجزي على Sharm GO\n{0}\nرقم الطلب: {1}', [items.map((e) => '• ${e.service?.title ?? ''} ${e.start != null ? sgDateShort(e.start!) : ''}').join('\n'), code])))),
                  ),
                ]),
                if (!paidOk && order['can_retry'] == true) ...[
                  const SizedBox(height: 10),
                  SgButton(tr('ادفع تاني'), onPressed: () async {
                    try {
                      final r = await ref.read(sgApiProvider).post('/cart-order/$code/pay-again');
                      final url = sgStr(sgMap(r['payment'])['url']);
                      if (url != null) await launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView);
                      ref.invalidate(sgOrderProvider(code));
                    } on SgApiException catch (e) {
                      if (context.mounted) sgToast(context, e.message, error: true);
                    }
                  }),
                ],
                const SizedBox(height: 22),
                _upsell(context, items),
                const SizedBox(height: 16),
                SgButton(tr('اعرض حجوزاتي'), kind: SgButtonKind.navy, onPressed: () => context.go('/reservations')),
              ]),
            );
          },
        ),
      ),
    );
  }

  Widget _ticket(BuildContext context, WidgetRef ref, List<SgCartItem> items, Map<String, dynamic> order) {
    final first = items.firstOrNull;
    final tickets = ref.watch(sgOrderTicketsProvider(code)).value ?? const <SgTicket>[];
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: SG.line),
        boxShadow: SG.cardShadow,
      ),
      child: Column(children: [
        SgImage(
          url: first?.service?.image,
          mood: SgMoodGradient.forType(first?.type, 0),
          height: 130,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(27)),
          darken: true,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SgSticker('\u2066GO!\u2069'),
              const Spacer(),
              Text(
                  items.every((i) => i.type == 'product') && items.length > 1
                      ? trf('طلبك · {0} منتجات', [items.length])
                      : (items.length > 1 ? trf('رحلتك · {0} حجوزات', [items.length]) : (first?.service?.title ?? 'Sharm GO')),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.display(19, color: Colors.white)),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            for (final i in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  Text('${sgTypeSingular[i.type] ?? ''} · ', style: SG.body(13, weight: FontWeight.w700, color: SG.purple)),
                  Expanded(
                    child: Text('${i.service?.title ?? ''} · ${sgCartItemMeta(i)}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(13)),
                  ),
                ]),
              ),
            const Divider(height: 22),
            if (tickets.isNotEmpty) ...[
              SgTicketsPager(tickets, showService: items.length > 1),
              const SizedBox(height: 12),
            ],
            Text(tr('رقم الطلب'), style: SG.body(12, color: SG.muted)),
            SelectableText(code, style: SG.display(20).copyWith(letterSpacing: 1.5)),
            const SizedBox(height: 4),
            Text(trf('الإجمالي {0}', [sgMoney(sgNum(order['total']), free: false)]), style: SG.body(13, weight: FontWeight.w700)),
          ]),
        ),
      ]),
    );
  }

  Widget _upsell(BuildContext context, List<SgCartItem> items) {
    final have = items.map((e) => e.type).toSet();
    final next = !have.contains('car') ? (tr('محتاج ترانسفير من المطار؟'), '/cars') : (tr('عشا أو سهرة بالليل؟'), '/events');
    return Material(
      color: SG.purpleSoft,
      borderRadius: SG.signature(24, 70),
      child: InkWell(
        borderRadius: SG.signature(24, 70),
        onTap: () => context.push(next.$2),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('كمّل رحلتك'), style: SG.display(18)),
                Text(next.$1, style: SG.body(13, color: SG.text2)),
              ]),
            ),
            Text(tr('ضيف ←'), style: SG.body(14, weight: FontWeight.w700, color: SG.purple)),
          ]),
        ),
      ),
    );
  }
}
