import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_endpoints.dart';
import '../../../features/auth/auth_provider.dart';
import '../../data/sg_api.dart';
import '../../data/sg_models.dart';
import '../../data/sg_prefs.dart';
import '../../i18n/sg_i18n.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_booking.dart';
import '../../widgets/sg_widgets.dart';

/// AppPayment — step 3 of 3: contact details, payment method (from `/gateways`), coupon, pay the whole cart.
class SgPaymentScreen extends ConsumerStatefulWidget {
  const SgPaymentScreen({super.key});
  @override
  ConsumerState<SgPaymentScreen> createState() => _State();
}

class _State extends ConsumerState<SgPaymentScreen> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final address = TextEditingController();
  final area = TextEditingController();
  final note = TextEditingController();
  bool saveAddress = true, addressLoaded = false;
  final coupon = TextEditingController();
  String? gateway;
  String? appliedCoupon;
  num discount = 0;
  String? couponMsg;
  bool busy = false, agree = true;
  Map<String, dynamic>? errors;

  @override
  void initState() {
    super.initState();
    final u = ref.read(authProvider).user;
    if (u != null) {
      name.text = [u.firstName, u.lastName].whereType<String>().join(' ').trim();
      if (name.text.isEmpty) name.text = u.displayName;
      phone.text = u.phone ?? '';
      email.text = u.email;
    }
    // Saved delivery address from the profile.
    ref.read(sgMeProvider.future).then((me) {
      if (!mounted || me == null || addressLoaded) return;
      setState(() {
        addressLoaded = true;
        if (address.text.isEmpty) address.text = sgStr(me['address']) ?? '';
        if (area.text.isEmpty) area.text = sgStr(me['city']) ?? '';
      });
    }).catchError((_) {});
  }

  /// Keeps the profile's delivery address in sync with what was just used.
  Future<void> _rememberAddress() async {
    final me = ref.read(sgMeProvider).valueOrNull;
    if (me == null) return;
    if (sgStr(me['address']) == address.text.trim() && sgStr(me['city']) == area.text.trim()) return;
    try {
      await ref.read(sgApiProvider).updateMe({
        'first_name': sgStr(me['first_name']) ?? '',
        'last_name': sgStr(me['last_name']) ?? '',
        'email': sgStr(me['email']) ?? '',
        'address': address.text.trim(),
        'city': area.text.trim(),
      });
      ref.invalidate(sgMeProvider);
    } catch (_) {}
  }

  @override
  void dispose() {
    for (final c in [name, phone, email, address, area, note, coupon]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _applyCoupon() async {
    final code = coupon.text.trim();
    if (code.isEmpty) return;
    try {
      final m = await ref.read(sgApiProvider).applyCoupon(code);
      setState(() {
        appliedCoupon = code;
        discount = sgNum(m['discount']) ?? sgNum(sgMap(m['data'])['discount']) ?? 0;
        couponMsg = sgStr(m['message']) ?? tr('اتطبّق الخصم ✓');
      });
    } on SgApiException catch (e) {
      setState(() {
        appliedCoupon = null;
        discount = 0;
        couponMsg = e.message;
      });
    }
  }

  Future<void> _pay(SgCart cart) async {
    if (gateway == null) {
      sgToast(context, tr('اختار طريقة الدفع'), error: true);
      return;
    }
    if (cart.needsAddress && address.text.trim().isEmpty) {
      setState(() => errors = {'address': [tr('اكتب عنوان التوصيل')]});
      sgToast(context, tr('اكتب عنوان التوصيل'), error: true);
      return;
    }
    final parts = name.text.trim().split(RegExp(r'\s+'));
    setState(() {
      busy = true;
      errors = null;
    });
    try {
      final m = await ref.read(sgApiProvider).checkout({
        'first_name': parts.first,
        'last_name': parts.length > 1 ? parts.sublist(1).join(' ') : parts.first,
        'email': email.text.trim(),
        'phone': phone.text.trim(),
        if (cart.needsAddress) 'address': [address.text.trim(), area.text.trim()].where((e) => e.isNotEmpty).join('، '),
        if (note.text.trim().isNotEmpty) 'note': note.text.trim(),
        'payment_gateway': gateway,
        if (appliedCoupon != null) 'coupon_code': appliedCoupon,
      });
      final code = sgStr(m['order_code']) ?? sgStr(sgMap(m['data'])['order_code']);
      final payment = sgMap(m['payment']);
      if (cart.needsAddress && saveAddress) await _rememberAddress();
      ref.invalidate(sgCartProvider);
      ref.invalidate(sgBookingsProvider);
      if (!mounted) return;
      if (sgStr(payment['url']) != null) {
        await launchUrl(Uri.parse(payment['url']), mode: LaunchMode.inAppBrowserView);
      }
      if (mounted && code != null) context.go('/booking-success/$code');
    } on SgApiException catch (e) {
      if (!mounted) return;
      setState(() => errors = e.errors);
      sgToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String? _err(String k) {
    final v = errors?[k];
    if (v is List && v.isNotEmpty) return v.first.toString();
    return v?.toString();
  }

  @override
  Widget build(BuildContext context) {
    final cartRes = ref.watch(sgCartProvider);
    final gws = ref.watch(sgGatewaysProvider);
    final cart = cartRes.valueOrNull;
    final total = cart == null ? 0 : (cart.subtotal - discount).clamp(0, double.infinity);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: cart == null
            ? (cartRes.hasError ? SgError(error: cartRes.error, onRetry: () => ref.invalidate(sgCartProvider)) : const SgLoading(height: double.infinity))
            : ListView(padding: const EdgeInsets.fromLTRB(0, 0, 0, 24), children: [
                SgTopBar(title: tr('الدفع'), subtitle: tr('الخطوة 3 من 3')),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: SG.surface, borderRadius: BorderRadius.circular(22)),
                      child: Column(children: [
                        Row(children: [
                          Expanded(child: Text(trf('سلة رحلاتك · {0} حجوزات', [cart.count]), style: SG.body(14, weight: FontWeight.w700))),
                          GestureDetector(
                            onTap: () => context.canPop() ? context.pop() : context.go('/cart'),
                            child: Text(tr('تعديل'), style: SG.body(13, weight: FontWeight.w700, color: SG.blue)),
                          ),
                        ]),
                        const SizedBox(height: 6),
                        for (final i in cart.items)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(children: [
                              Text('${sgTypeSingular[i.type] ?? ''} · ', style: SG.body(13, weight: FontWeight.w700, color: SG.purple)),
                              Expanded(child: Text(i.service?.title ?? i.code, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(13))),
                              Text(sgMoney(i.total, free: false), style: SG.body(13, weight: FontWeight.w600)),
                            ]),
                          ),
                      ]),
                    ),
                    SgSecTitle(tr('بياناتك')),
                    _field(name, tr('الاسم بالكامل (زي الباسبور)'), err: _err('first_name') ?? _err('last_name')),
                    _field(phone, tr('الموبايل (واتساب)'), type: TextInputType.phone, ltr: true, err: _err('phone')),
                    _field(email, tr('الإيميل (للتذاكر والفاتورة)'), type: TextInputType.emailAddress, ltr: true, err: _err('email')),
                    if (cart.needsAddress) ...[
                      SgSecTitle(tr('عنوان التوصيل')),
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(color: SG.tealSoft, borderRadius: BorderRadius.circular(16)),
                        child: Row(children: [
                          const Icon(Icons.delivery_dining_rounded, color: SG.tealDark),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(tr('منتجات المتجر بتوصل لفندقك أو بيتك. اكتب اسم الفندق ورقم الغرفة لو مقيم في فندق.'),
                                style: SG.body(12, color: SG.tealDark, weight: FontWeight.w600)),
                          ),
                        ]),
                      ),
                      _field(area, tr('المنطقة / المدينة (مثلاً: خليج نعمة)')),
                      _field(address, tr('العنوان بالتفصيل (الفندق، رقم الغرفة، الشارع)'), err: _err('address'), lines: 2),
                      _field(note, tr('ملاحظة للتوصيل (اختياري)')),
                      CheckboxListTile(
                        value: saveAddress,
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: SG.purple,
                        onChanged: (v) => setState(() => saveAddress = v ?? false),
                        title: Text(tr('احفظ العنوان ده في حسابي'), style: SG.body(13, weight: FontWeight.w600)),
                      ),
                    ],
                    SgSecTitle(tr('طريقة الدفع')),
                    gws.when(
                      loading: () => const SgLoading(height: 100),
                      error: (e, _) => SgError(error: e, onRetry: () => ref.invalidate(sgGatewaysProvider)),
                      data: (list) {
                        final usable = list.where((g) => g.offline || g.supportsCart).toList();
                        if (usable.isEmpty) {
                          return Text(tr('مفيش طريقة دفع متاحة للسلة دلوقتي. كلمنا وهنساعدك.'), style: SG.body(14, color: SG.muted));
                        }
                        if (gateway == null && usable.isNotEmpty) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted && gateway == null) setState(() => gateway = usable.first.key);
                          });
                        }
                        return Column(children: [
                          for (final g in usable)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: SgSelectTile(
                                selected: gateway == g.key,
                                onTap: () => setState(() => gateway = g.key),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(g.name, style: SG.body(15, weight: FontWeight.w700)),
                                  Text(g.offline ? tr('الدفع عند التأكيد') : tr('دفع أونلاين آمن'), style: SG.body(12, color: SG.muted)),
                                ]),
                              ),
                            ),
                        ]);
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: TextField(controller: coupon, decoration: InputDecoration(hintText: tr('كود خصم')))),
                      const SizedBox(width: 8),
                      SgButton(tr('طبّق'), kind: SgButtonKind.navy, expand: false, height: 52, fontSize: 15, onPressed: _applyCoupon),
                    ]),
                    if (couponMsg != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(couponMsg!, style: SG.body(12, weight: FontWeight.w600, color: appliedCoupon != null ? SG.tealDark : SG.danger)),
                      ),
                    SgSummary(
                      lines: [
                        (tr('المجموع'), sgMoney(cart.subtotal, free: false)),
                        if (discount > 0) (tr('خصم'), '− ${sgMoney(discount)}'),
                      ],
                      total: sgMoney(total, free: false),
                    ),
                    if (!SgFmt.currency.isMain)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(trf('هيتم الدفع بالدولار: {0}', [sgUsd(total)]),
                            style: SG.body(12, weight: FontWeight.w600, color: SG.tealDark)),
                      ),
                    const SizedBox(height: 10),
                    Row(children: [
                      Checkbox(value: agree, activeColor: SG.purple, onChanged: (v) => setState(() => agree = v ?? false)),
                      Expanded(
                        child: Wrap(children: [
                          Text(tr('موافق على '), style: SG.body(13, color: SG.muted)),
                          GestureDetector(
                            onTap: () => launchUrl(Uri.parse('${ApiEndpoints.baseUrlB}/page/terms-and-conditions'), mode: LaunchMode.inAppBrowserView),
                            child: Text(tr('الشروط'), style: SG.body(13, weight: FontWeight.w700, color: SG.blue)),
                          ),
                          Text(tr(' و'), style: SG.body(13, color: SG.muted)),
                          GestureDetector(
                            onTap: () => launchUrl(Uri.parse('${ApiEndpoints.baseUrlB}/page/cancellation-policy'), mode: LaunchMode.inAppBrowserView),
                            child: Text(tr('سياسة الإلغاء'), style: SG.body(13, weight: FontWeight.w700, color: SG.blue)),
                          ),
                          Text(tr(' لكل حجز.'), style: SG.body(13, color: SG.muted)),
                        ]),
                      ),
                    ]),
                  ]),
                ),
              ]),
      ),
      bottomNavigationBar: cart == null || cart.items.isEmpty
          ? null
          : Container(
              decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: SG.line))),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SgButton(trf('ادفع {0}', [sgMoney(total, free: false)]),
                        height: 56, fontSize: 17, loading: busy, onPressed: agree ? () => _pay(cart) : null),
                    const SizedBox(height: 6),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.lock_rounded, size: 14, color: SG.muted),
                      const SizedBox(width: 4),
                      Text(tr('دفع آمن ومشفّر'), style: SG.body(12, color: SG.muted)),
                    ]),
                  ]),
                ),
              ),
            ),
    );
  }

  Widget _field(TextEditingController c, String label, {TextInputType? type, bool ltr = false, String? err, int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          maxLines: lines,
          keyboardType: type,
          textDirection: ltr ? TextDirection.ltr : null,
          decoration: InputDecoration(labelText: label, errorText: err),
        ),
      );
}

