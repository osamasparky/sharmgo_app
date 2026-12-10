import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_endpoints.dart';
import '../../../features/auth/auth_provider.dart';
import '../../data/sg_api.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_widgets.dart';
import '../../i18n/sg_i18n.dart';

enum _Step { phone, code, register, email }

class _Country {
  final String flag, dial, name;
  final int len;
  const _Country(this.flag, this.dial, this.name, this.len);
}

List<_Country> get _countries => [
  _Country('🇪🇬', '+20', tr('مصر'), 10),
  _Country('🇸🇦', '+966', tr('السعودية'), 9),
  _Country('🇦🇪', '+971', tr('الإمارات'), 9),
  _Country('🇰🇼', '+965', tr('الكويت'), 8),
  _Country('🇯🇴', '+962', tr('الأردن'), 9),
  _Country('🇬🇧', '+44', 'UK', 10),
  _Country('🇩🇪', '+49', 'Deutschland', 11),
  _Country('🇮🇹', '+39', 'Italia', 10),
  _Country('🇷🇺', '+7', 'Россия', 10),
  _Country('🇺🇦', '+380', 'Україна', 9),
  _Country('🇵🇱', '+48', 'Polska', 9),
];

/// AppLogin — phone → OTP (with register step for new numbers); email as secondary.
class SgLoginScreen extends ConsumerStatefulWidget {
  final String? redirect;
  const SgLoginScreen({super.key, this.redirect});
  @override
  ConsumerState<SgLoginScreen> createState() => _SgLoginScreenState();
}

class _SgLoginScreenState extends ConsumerState<SgLoginScreen> {
  _Step step = _Step.phone;
  _Country country = _countries.first;
  final phone = TextEditingController();
  final code = TextEditingController();
  final first = TextEditingController();
  final last = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  bool isRegister = false;
  String? error;
  int resendIn = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in [phone, code, first, last, email, password]) {
      c.dispose();
    }
    super.dispose();
  }

  String get e164 {
    var n = phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (n.startsWith('0')) n = n.substring(1);
    return '${country.dial}$n';
  }

  void _startTimer() {
    resendIn = 60;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => resendIn = resendIn > 0 ? resendIn - 1 : 0);
      if (resendIn == 0) t.cancel();
    });
  }

  void _done() {
    ref.invalidate(sgCartProvider);
    final r = widget.redirect;
    if (r != null && r.isNotEmpty) {
      context.go(r);
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  Future<void> _sendCode({bool register = false}) async {
    final digits = phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 7) {
      setState(() => error = tr('اكتب رقم موبايل صحيح'));
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final api = ref.read(sgApiProvider);
    try {
      await api.sendOtp(e164, register ? 'register' : 'login');
      isRegister = register;
      setState(() => step = _Step.code);
      _startTimer();
    } on SgApiException catch (e) {
      if (!register && e.code == 'phone_not_registered') {
        // New number → register flow (same OTP screen, then name step).
        try {
          await api.sendOtp(e164, 'register');
          isRegister = true;
          setState(() => step = _Step.code);
          _startTimer();
          if (mounted) sgToast(context, tr('أول مرة معانا! هنعملك حساب بالرقم ده.'));
        } on SgApiException catch (e2) {
          setState(() => error = e2.message);
        }
      } else {
        setState(() => error = e.message);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _verify() async {
    if (code.text.trim().length < 4) {
      setState(() => error = tr('اكتب الكود اللي وصلك'));
      return;
    }
    if (isRegister) {
      setState(() {
        step = _Step.register;
        error = null;
      });
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final ok = await ref.read(authProvider.notifier).loginWithPhone(phone: e164, code: code.text.trim());
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) {
      _done();
    } else {
      setState(() => error = ref.read(authProvider).errorMessage ?? tr('الكود مش صحيح'));
    }
  }

  Future<void> _register() async {
    if (first.text.trim().isEmpty || last.text.trim().isEmpty) {
      setState(() => error = tr('اكتب اسمك الأول واسم العيلة'));
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final ok = await ref.read(authProvider.notifier).registerWithPhone(
          phone: e164,
          code: code.text.trim(),
          firstName: first.text.trim(),
          lastName: last.text.trim(),
          email: email.text.trim().isEmpty ? null : email.text.trim(),
        );
    if (!mounted) return;
    setState(() => busy = false);
    if (ok && ref.read(authProvider).isAuthenticated) {
      _done();
    } else {
      setState(() => error = ref.read(authProvider).errorMessage ?? tr('مش قادرين نعمل الحساب دلوقتي'));
    }
  }

  Future<void> _emailLogin() async {
    if (email.text.trim().isEmpty || password.text.isEmpty) {
      setState(() => error = tr('اكتب الإيميل وكلمة السر'));
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final ok = await ref.read(authProvider.notifier).login(email.text.trim(), password.text);
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) {
      _done();
    } else {
      setState(() => error = ref.read(authProvider).errorMessage ?? tr('الإيميل أو كلمة السر غلط'));
    }
  }

  Future<void> _pickCountry() async {
    final c = await sgSheet<_Country>(context,
        title: tr('كود الدولة'),
        builder: (ctx) => ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(12, 0, 12, 20), children: [
              for (final c in _countries)
                ListTile(
                  leading: Text(c.flag, style: const TextStyle(fontSize: 24)),
                  title: Text(c.name, style: SG.body(15, weight: FontWeight.w600)),
                  trailing: Text(c.dial, textDirection: TextDirection.ltr, style: SG.body(15, weight: FontWeight.w700)),
                  onTap: () => Navigator.pop(ctx, c),
                ),
            ]));
    if (c != null) setState(() => country = c);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: ListView(padding: EdgeInsets.zero, children: [
          _hero(context),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
            child: AnimatedSwitcher(duration: const Duration(milliseconds: 220), child: _body()),
          ),
        ]),
      ),
    );
  }

  Widget _hero(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    // Ras Mohammed reef (assets/images/CREDITS.md), darkened so the logo reads.
    return Container(
      height: 330 + top * .3,
      decoration: const BoxDecoration(
        color: SG.navy,
        borderRadius: BorderRadius.only(bottomLeft: Radius.circular(120)),
        image: DecorationImage(
          image: AssetImage('assets/images/ras_mohammed_reef.jpg'),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(Color(0x8C0E1A44), BlendMode.srcATop),
        ),
      ),
      child: Stack(children: [
        PositionedDirectional(
          top: top + 12,
          start: 16,
          child: step == _Step.phone
              ? SgIconButton(Icons.close_rounded, bg: const Color(0x33FFFFFF), fg: Colors.white, onTap: () => context.canPop() ? context.pop() : context.go('/home'), tooltip: tr('إغلاق'))
              : SgIconButton(Icons.arrow_back_ios_new_rounded,
                  bg: const Color(0x33FFFFFF),
                  fg: Colors.white,
                  tooltip: tr('رجوع'),
                  onTap: () => setState(() {
                        step = step == _Step.register ? _Step.code : _Step.phone;
                        error = null;
                      })),
        ),
        Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(height: top * .5),
            SvgPicture.asset('assets/brand/sharmgo-lockup-horizontal-ar-white.svg', height: 82),
            const SizedBox(height: 14),
            const SgSticker('\u2066GO!\u2069', fontSize: 18),
          ]),
        ),
        Positioned(bottom: 14, right: 18, child: SgPill.caption(tr('شعاب رأس محمد'))),
      ]),
    );
  }

  Widget _errorText() => error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(error!, style: SG.body(13, weight: FontWeight.w600, color: SG.danger)),
        );

  Widget _field(String label, TextEditingController c,
          {TextInputType? type, bool obscure = false, TextDirection? dir, Widget? trailing, List<TextInputFormatter>? fmt, String? hint}) =>
      Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
        decoration: BoxDecoration(color: SG.surface, borderRadius: BorderRadius.circular(SG.rMd)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: SG.body(12, weight: FontWeight.w600, color: SG.muted)),
              TextField(
                controller: c,
                keyboardType: type,
                obscureText: obscure,
                textDirection: dir,
                inputFormatters: fmt,
                style: SG.body(17, weight: FontWeight.w700),
                decoration: InputDecoration(
                  isDense: true,
                  filled: false,
                  hintText: hint,
                  contentPadding: const EdgeInsets.only(top: 4),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ]),
          ),
          if (trailing != null) trailing,
        ]),
      );

  Widget _body() {
    switch (step) {
      case _Step.phone:
        return Column(key: const ValueKey('phone'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('أهلاً بيك في شرم'), style: SG.display(28)),
          const SizedBox(height: 6),
          Text(tr('ادخل برقم موبايلك عشان تحجز وتتابع رحلاتك.'), style: SG.body(15, color: SG.muted)),
          const SizedBox(height: 20),
          _field(tr('رقم الموبايل'), phone,
              type: TextInputType.phone,
              dir: TextDirection.ltr,
              hint: '10 1234 5678',
              fmt: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(13)],
              trailing: Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: SG.line)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _pickCountry,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Text('${country.dial} ▾', textDirection: TextDirection.ltr, style: SG.body(15, weight: FontWeight.w700)),
                  ),
                ),
              )),
          _errorText(),
          const SizedBox(height: 16),
          SgButton(tr('ابعت كود التحقق'), onPressed: () => _sendCode(), loading: busy, height: 56, fontSize: 17),
          const SizedBox(height: 18),
          Row(children: [
            const Expanded(child: Divider()),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(tr('أو'), style: SG.body(13, color: SG.muted))),
            const Expanded(child: Divider()),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
                child: SgButton(tr('بالإيميل'),
                    kind: SgButtonKind.outline, height: 48, fontSize: 15, icon: Icons.mail_outline_rounded,
                    onPressed: () => setState(() {
                          step = _Step.email;
                          error = null;
                        }))),
            const SizedBox(width: 10),
            Expanded(
                child: SgButton(tr('حساب جديد'),
                    kind: SgButtonKind.outline, height: 48, fontSize: 15, icon: Icons.person_add_alt_rounded,
                    onPressed: () => context.push('/register'))),
          ]),
          const SizedBox(height: 18),
          Center(
            child: TextButton(onPressed: () => context.go('/home'), child: Text(tr('تصفّح من غير حساب'))),
          ),
          const SizedBox(height: 6),
          _terms(),
        ]);
      case _Step.code:
        return Column(key: const ValueKey('code'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('اكتب الكود'), style: SG.display(28)),
          const SizedBox(height: 6),
          Text.rich(TextSpan(style: SG.body(15, color: SG.muted), children: [
            TextSpan(text: tr('بعتنالك كود على ')),
            TextSpan(text: e164, style: SG.body(15, weight: FontWeight.w700)),
          ]), textDirection: TextDirection.rtl),
          const SizedBox(height: 20),
          TextField(
            controller: code,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: SG.display(30).copyWith(letterSpacing: 14),
            decoration: const InputDecoration(counterText: '', hintText: '••••••'),
            onChanged: (v) {
              if (v.length == 6) _verify();
            },
          ),
          _errorText(),
          const SizedBox(height: 16),
          SgButton(isRegister ? tr('كمّل') : tr('تأكيد ودخول'), onPressed: _verify, loading: busy, height: 56, fontSize: 17),
          const SizedBox(height: 10),
          Center(
            child: TextButton(
              onPressed: resendIn > 0 || busy ? null : () => _sendCode(register: isRegister),
              child: Text(resendIn > 0 ? trf('إعادة الإرسال بعد {0} ث', [resendIn]) : tr('ابعت الكود تاني')),
            ),
          ),
        ]);
      case _Step.register:
        return Column(key: const ValueKey('reg'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('نتعرّف عليك'), style: SG.display(28)),
          const SizedBox(height: 6),
          Text(tr('اسمك هيظهر على التذاكر والحجوزات.'), style: SG.body(15, color: SG.muted)),
          const SizedBox(height: 20),
          _field(tr('الاسم الأول'), first),
          const SizedBox(height: 10),
          _field(tr('اسم العيلة'), last),
          const SizedBox(height: 10),
          _field(tr('الإيميل (اختياري)'), email, type: TextInputType.emailAddress, dir: TextDirection.ltr),
          _errorText(),
          const SizedBox(height: 16),
          SgButton(tr('اعمل الحساب'), onPressed: _register, loading: busy, height: 56, fontSize: 17),
          const SizedBox(height: 12),
          _terms(),
        ]);
      case _Step.email:
        return Column(key: const ValueKey('email'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('ادخل بالإيميل'), style: SG.display(28)),
          const SizedBox(height: 20),
          _field(tr('الإيميل'), email, type: TextInputType.emailAddress, dir: TextDirection.ltr),
          const SizedBox(height: 10),
          _field(tr('كلمة السر'), password, obscure: true, dir: TextDirection.ltr),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(onPressed: () => context.push('/forgot-password'), child: Text(tr('نسيت كلمة السر؟'))),
          ),
          _errorText(),
          const SizedBox(height: 8),
          SgButton(tr('دخول'), onPressed: _emailLogin, loading: busy, height: 56, fontSize: 17),
          const SizedBox(height: 10),
          SgButton(tr('ادخل برقم الموبايل'),
              kind: SgButtonKind.outline,
              height: 48,
              fontSize: 15,
              onPressed: () => setState(() {
                    step = _Step.phone;
                    error = null;
                  })),
        ]);
    }
  }

  Widget _terms() => Wrap(alignment: WrapAlignment.center, children: [
        Text(tr('بالدخول إنت موافق على '), style: SG.body(12, color: SG.muted)),
        GestureDetector(
            onTap: () => launchUrl(Uri.parse('${ApiEndpoints.baseUrlB}/page/terms-and-conditions'), mode: LaunchMode.inAppBrowserView),
            child: Text(tr('الشروط'), style: SG.body(12, weight: FontWeight.w700, color: SG.blue))),
        Text(tr(' و'), style: SG.body(12, color: SG.muted)),
        GestureDetector(
            onTap: () => launchUrl(Uri.parse('${ApiEndpoints.baseUrlB}/page/privacy-policy'), mode: LaunchMode.inAppBrowserView),
            child: Text(tr('سياسة الخصوصية'), style: SG.body(12, weight: FontWeight.w700, color: SG.blue))),
      ]);
}
