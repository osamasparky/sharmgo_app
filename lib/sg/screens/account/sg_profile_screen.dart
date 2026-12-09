import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../features/auth/auth_provider.dart';
import '../../data/sg_api.dart';
import '../../data/sg_models.dart';
import '../../data/sg_prefs.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_widgets.dart';
import '../../i18n/sg_i18n.dart';

/// AppProfile — header with stats + settings groups. (Wallet card hidden: no wallet API yet.)
class SgProfileScreen extends ConsumerWidget {
  const SgProfileScreen({super.key});

  void _open(String url, {bool external = false}) =>
      launchUrl(Uri.parse(url), mode: external ? LaunchMode.externalApplication : LaunchMode.inAppBrowserView);

  void _pickCurrency(BuildContext context, WidgetRef ref) {
    final names = {'usd': tr('دولار أمريكي'), 'egp': tr('جنيه مصري'), 'eur': tr('يورو')};
    sgSheet<void>(context, title: tr('العملة'), builder: (ctx) {
      final list = ref.read(sgCurrenciesProvider).valueOrNull ?? const [SgCurrency.usd];
      final now = ref.read(sgCurrencyProvider).code;
      return ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        for (final c in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SgSelectTile(
              selected: c.code == now,
              child: Row(children: [
                Expanded(child: Text(names[c.code] ?? c.code.toUpperCase(), style: SG.body(15, weight: FontWeight.w700))),
                Text('${c.code.toUpperCase()} ${c.symbol}', textDirection: TextDirection.ltr, style: SG.body(14, color: SG.muted)),
              ]),
              onTap: () {
                ref.read(sgCurrencyCodeProvider.notifier).set(c.code);
                Navigator.pop(ctx);
              },
            ),
          ),
        Text(tr('الأسعار بتتحوّل بسعر الموقع للعرض بس، والدفع بيتم بالدولار.'), style: SG.body(12, color: SG.muted)),
      ]);
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top = MediaQuery.of(context).padding.top;
    final auth = ref.watch(authProvider);
    final u = auth.user;
    final trips = ref.watch(sgBookingsProvider).valueOrNull?.where((b) => b.status != 'draft').length;
    final favs = ref.watch(sgWishlistProvider).valueOrNull?.length;
    final isAr = ref.watch(localeProvider).languageCode == 'ar';
    final site = ApiEndpoints.baseUrlB;
    final cur = ref.watch(sgCurrencyProvider);
    final me = ref.watch(sgMeProvider).valueOrNull;

    Widget group(String title, List<Widget> rows) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(4, 24, 4, 8), child: Text(title, style: SG.body(13, weight: FontWeight.w700, color: SG.muted))),
          Container(
            decoration: BoxDecoration(border: Border.all(color: SG.line), borderRadius: BorderRadius.circular(22)),
            child: Column(children: [
              for (var i = 0; i < rows.length; i++) ...[if (i > 0) const Divider(indent: 16, endIndent: 16), rows[i]],
            ]),
          ),
        ]);

    Widget row(IconData icon, String label, {String? value, String? sub, VoidCallback? onTap, Color color = SG.navy}) => ListTile(
          onTap: onTap,
          leading: Icon(icon, color: color == SG.navy ? SG.purple : color),
          title: Text(label, style: SG.body(15, weight: FontWeight.w600, color: color)),
          subtitle: sub == null ? null : Text(sub, style: SG.body(12, color: SG.muted)),
          trailing: value != null
              ? Text(value, style: SG.body(13, color: SG.muted))
              : (onTap == null ? null : const Icon(Icons.chevron_right_rounded, color: SG.muted)),
        );

    return ListView(padding: EdgeInsets.fromLTRB(20, top + 16, 20, 32), children: [
      Text(tr('حسابي'), style: SG.display(28)),
      const SizedBox(height: 16),
      if (!auth.isAuthenticated)
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: SG.purpleSoft, borderRadius: SG.signature(28, 90)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('أهلاً بيك في شرم'), style: SG.display(22)),
            const SizedBox(height: 4),
            Text(tr('ادخل برقم موبايلك عشان تحجز وتتابع رحلاتك.'), style: SG.body(14, color: SG.text2)),
            const SizedBox(height: 14),
            SgButton(tr('دخول / حساب جديد'), expand: false, height: 48, fontSize: 15, onPressed: () => context.push('/login?redirect=/profile')),
          ]),
        )
      else
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: SG.navy, borderRadius: SG.signature(28, 90)),
          child: Column(children: [
            Row(children: [
              SgAvatar(url: sgStr(me?['avatar_url']) ?? u?.avatarUrl, size: 60, initials: (u?.displayName ?? '').characters.firstOrNull),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(u?.displayName ?? '', style: SG.display(19, color: Colors.white)),
                  Text(u?.phone ?? u?.email ?? '', textDirection: TextDirection.ltr, style: SG.body(13, color: SG.onDark)),
                ]),
              ),
              SgButton(tr('تعديل'), kind: SgButtonKind.light, expand: false, height: 38, fontSize: 13, onPressed: () => context.push('/edit-profile')),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              for (final s in [('${trips ?? 0}', tr('حجز')), ('${favs ?? 0}', tr('مفضلة'))])
                Expanded(
                  child: Container(
                    margin: const EdgeInsetsDirectional.only(end: 8),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(color: SG.navy2, borderRadius: BorderRadius.circular(16)),
                    child: Column(children: [
                      Text(s.$1, style: SG.display(20, color: Colors.white)),
                      Text(s.$2, style: SG.body(12, color: SG.onDark)),
                    ]),
                  ),
                ),
            ]),
          ]),
        ),
      if (me?['can_scan_tickets'] == true) ...[
        const SizedBox(height: 16),
        SgCardBox(
          color: SG.tealSoft,
          border: false,
          padding: const EdgeInsets.all(16),
          onTap: () => context.push('/provider'),
          child: Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: SG.teal, borderRadius: BorderRadius.circular(16)),
              child: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('أدوات مقدم الخدمة'), style: SG.body(16, weight: FontWeight.w800)),
                Text(tr('امسح تذاكر الضيوف وتابع الحضور'), style: SG.body(13, color: SG.text2)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: SG.tealDark),
          ]),
        ),
      ],
      if (auth.isAuthenticated)
        group(tr('الحساب'), [
          row(Icons.person_outline_rounded, tr('بياناتي'), onTap: () => context.push('/edit-profile')),
          row(Icons.confirmation_number_outlined, tr('حجوزاتي'), onTap: () => context.go('/reservations')),
          row(Icons.shopping_bag_outlined, tr('سلة رحلاتك'), onTap: () => context.go('/cart')),
          row(Icons.favorite_border_rounded, tr('المفضلة'), onTap: () => context.go('/reservations?tab=fav')),
        ]),
      group(tr('التفضيلات'), [
        row(Icons.language_rounded, tr('اللغة'), value: isAr ? tr('العربية') : 'English', onTap: () {
          ref.read(localeProvider.notifier).setLocale(isAr ? 'en' : 'ar');
        }),
        row(Icons.attach_money_rounded, tr('العملة'), value: '\u2066${cur.code.toUpperCase()} ${cur.symbol}\u2069', onTap: () => _pickCurrency(context, ref)),
        row(Icons.notifications_none_rounded, tr('الإشعارات والعروض'), onTap: () => context.push('/notifications')),
      ]),
      group(tr('المساعدة'), [
        row(Icons.chat_rounded, tr('كلّمنا على واتساب'), sub: tr('متاحين 24/7'), onTap: () => _open('https://wa.me/201112527111', external: true)),
        row(Icons.help_outline_rounded, tr('الأسئلة الشائعة وسياسة الإلغاء'), onTap: () => _open('$site/page/cancellation-policy')),
        row(Icons.handshake_outlined, tr('انضم كشريك أو مرشد'), onTap: () => _open('$site/page/become-a-vendor')),
        row(Icons.mail_outline_rounded, 'contact@Sharmgo.com', onTap: () => _open('mailto:contact@Sharmgo.com', external: true)),
      ]),
      if (auth.isAuthenticated) ...[
        const SizedBox(height: 16),
        row(Icons.logout_rounded, tr('تسجيل الخروج'), color: SG.danger, onTap: () async {
          await ref.read(authProvider.notifier).logout();
          ref.invalidate(sgCartProvider);
          ref.invalidate(sgMeProvider);
          if (context.mounted) context.go('/home');
        }),
      ],
      const SizedBox(height: 16),
      Wrap(alignment: WrapAlignment.center, children: [
        GestureDetector(
            onTap: () => _open('$site/page/terms-and-conditions'), child: Text(tr('الشروط'), style: SG.body(12, color: SG.blue))),
        Text(' · ', style: SG.body(12, color: SG.muted)),
        GestureDetector(onTap: () => _open('$site/page/privacy-policy'), child: Text(tr('الخصوصية'), style: SG.body(12, color: SG.blue))),
        Text(' · Sharm GO', style: SG.body(12, color: SG.muted)),
      ]),
    ]);
  }
}
