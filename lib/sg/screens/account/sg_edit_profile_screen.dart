import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../features/auth/auth_provider.dart';
import '../../../features/auth/data/models/user_model.dart';
import '../../data/sg_api.dart';
import '../../data/sg_models.dart';
import '../../i18n/sg_i18n.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_booking.dart';
import '../../widgets/sg_widgets.dart';

/// My details: photo, name, contact and the delivery address the shop uses.
/// Changing the email or phone needs proof it's your account — the current
/// password, or a code sent to your current (verified) phone.
class SgEditProfileScreen extends ConsumerStatefulWidget {
  const SgEditProfileScreen({super.key});
  @override
  ConsumerState<SgEditProfileScreen> createState() => _State();
}

class _State extends ConsumerState<SgEditProfileScreen> {
  final first = TextEditingController();
  final last = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();
  final city = TextEditingController();
  final address = TextEditingController();
  Map<String, dynamic>? me;
  File? photo;
  bool busy = false, loaded = false;
  Map<String, dynamic>? errors;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final m = await ref.read(sgApiProvider).me();
      if (!mounted) return;
      setState(() {
        me = m;
        first.text = sgStr(m['first_name']) ?? '';
        last.text = sgStr(m['last_name']) ?? '';
        email.text = sgStr(m['email']) ?? '';
        phone.text = sgStr(m['phone']) ?? '';
        city.text = sgStr(m['city']) ?? '';
        address.text = sgStr(m['address']) ?? '';
        loaded = true;
      });
    } on SgApiException catch (e) {
      if (mounted) sgToast(context, e.message, error: true);
    }
  }

  @override
  void dispose() {
    for (final c in [first, last, email, phone, city, address]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final source = await sgSheet<ImageSource>(context, title: tr('صورة الحساب'), builder: (ctx) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined, color: SG.purple),
            title: Text(tr('من الصور'), style: SG.body(15, weight: FontWeight.w600)),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined, color: SG.purple),
            title: Text(tr('صوّر دلوقتي'), style: SG.body(15, weight: FontWeight.w600)),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
        ]),
      );
    });
    if (source == null) return;
    final x = await ImagePicker().pickImage(source: source, maxWidth: 1024, maxHeight: 1024, imageQuality: 85);
    if (x != null && mounted) setState(() => photo = File(x.path));
  }

  Future<void> _save({String? password, String? phoneCode}) async {
    setState(() {
      busy = true;
      errors = null;
    });
    final api = ref.read(sgApiProvider);
    try {
      int? avatarId;
      if (photo != null) avatarId = await api.uploadImage(photo!.path);
      await api.updateMe({
        'first_name': first.text.trim(),
        'last_name': last.text.trim(),
        'email': email.text.trim(),
        'phone': phone.text.trim(),
        'city': city.text.trim(),
        'address': address.text.trim(),
        if (avatarId != null) 'avatar_id': avatarId,
        if (password != null) 'current_password': password,
        if (phoneCode != null) 'current_phone_code': phoneCode,
      });
      final fresh = await api.me();
      final token = ref.read(authProvider).user?.token;
      ref.read(authProvider.notifier).updateUserState(UserModel.fromJson(fresh, fallbackToken: token));
      ref.invalidate(sgMeProvider);
      if (!mounted) return;
      photo = null;
      sgToast(context, tr('اتحفظت بياناتك ✓'));
      context.canPop() ? context.pop() : context.go('/profile');
    } on SgApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'current_password_required' && password == null && phoneCode == null) {
        setState(() => busy = false);
        final proof = await _askProof();
        if (proof != null) return _save(password: proof.$1, phoneCode: proof.$2);
        return;
      }
      setState(() => errors = e.errors);
      sgToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// (password, null) or (null, phone code) — null when cancelled.
  Future<(String?, String?)?> _askProof() {
    final ctrl = TextEditingController();
    final canSms = me?['phone_verified_at'] != null && (sgStr(me?['phone_e164']) ?? sgStr(me?['phone'])) != null;
    var bySms = false;
    var sending = false;
    return sgSheet<(String?, String?)>(context, title: tr('أكّد إنه حسابك'), builder: (ctx) {
      return StatefulBuilder(builder: (ctx, set) {
        Future<void> sendCode() async {
          set(() => sending = true);
          try {
            await ref.read(sgApiProvider).sendOtp(sgStr(me?['phone_e164']) ?? sgStr(me?['phone'])!, 'login');
            set(() => bySms = true);
          } on SgApiException catch (e) {
            if (ctx.mounted) sgToast(ctx, e.message, error: true);
          } finally {
            set(() => sending = false);
          }
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
              bySms
                  ? trf('بعتنا كود على {0}', ['\u2066${sgStr(me?['phone']) ?? ''}\u2069'])
                  : tr('لتغيير الإيميل أو رقم الموبايل اكتب كلمة السر الحالية.'),
              style: SG.body(14, color: SG.text2),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              obscureText: !bySms,
              keyboardType: bySms ? TextInputType.number : TextInputType.visiblePassword,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: bySms ? tr('الكود') : tr('كلمة السر الحالية')),
            ),
            const SizedBox(height: 14),
            SgButton(tr('تأكيد'), height: 50, onPressed: () {
              final v = ctrl.text.trim();
              if (v.isEmpty) return;
              Navigator.pop(ctx, bySms ? (null, v) : (v, null));
            }),
            if (canSms && !bySms) ...[
              const SizedBox(height: 8),
              SgButton(tr('مالكش كلمة سر؟ ابعتلي كود على موبايلي'),
                  kind: SgButtonKind.outline, height: 46, fontSize: 14, loading: sending, onPressed: sendCode),
            ],
          ]),
        );
      });
    });
  }

  String? _err(String k) {
    final v = errors?[k];
    if (v is List && v.isNotEmpty) return v.first.toString();
    return v?.toString();
  }

  Widget _field(TextEditingController c, String label,
          {String? err, TextInputType? type, bool ltr = false, IconData? icon, int lines = 1}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          keyboardType: type,
          maxLines: lines,
          textDirection: ltr ? TextDirection.ltr : null,
          decoration: InputDecoration(labelText: label, errorText: err, prefixIcon: icon == null ? null : Icon(icon, size: 20)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final avatar = sgStr(me?['avatar_url']);
    final initials = first.text.characters.firstOrNull;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: !loaded
            ? Column(children: [SgTopBar(title: tr('بياناتي')), const Expanded(child: SgLoading(height: double.infinity))])
            : ListView(padding: const EdgeInsets.only(bottom: 24), children: [
                SgTopBar(title: tr('بياناتي')),
                const SizedBox(height: 18),
                Center(
                  child: GestureDetector(
                    onTap: _pickPhoto,
                    child: Stack(clipBehavior: Clip.none, children: [
                      ClipOval(
                        child: SizedBox(
                          width: 108,
                          height: 108,
                          child: photo != null
                              ? Image.file(photo!, fit: BoxFit.cover)
                              : SgAvatar(url: avatar, size: 108, initials: initials),
                        ),
                      ),
                      PositionedDirectional(
                        bottom: 0,
                        end: 0,
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                              color: SG.purple, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                          child: const Icon(Icons.photo_camera_rounded, size: 18, color: Colors.white),
                        ),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: TextButton(onPressed: _pickPhoto, child: Text(tr('غيّر الصورة'), style: SG.body(14, weight: FontWeight.w700, color: SG.purple))),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SgSecTitle(tr('الاسم')),
                    Row(children: [
                      Expanded(child: _field(first, tr('الاسم الأول'), err: _err('first_name'))),
                      const SizedBox(width: 10),
                      Expanded(child: _field(last, tr('اسم العيلة'), err: _err('last_name'))),
                    ]),
                    SgSecTitle(tr('التواصل')),
                    _field(phone, tr('الموبايل (واتساب)'), type: TextInputType.phone, ltr: true, icon: Icons.phone_rounded, err: _err('phone')),
                    _field(email, tr('الإيميل'), type: TextInputType.emailAddress, ltr: true, icon: Icons.mail_outline_rounded, err: _err('email')),
                    SgSecTitle(tr('عنوان التوصيل')),
                    Text(tr('هنستخدمه لتوصيل طلبات متجر الهدايا — اكتب الفندق ورقم الغرفة لو مقيم في فندق.'),
                        style: SG.body(13, color: SG.muted)),
                    const SizedBox(height: 10),
                    _field(city, tr('المنطقة / المدينة'), icon: Icons.location_city_rounded, err: _err('city')),
                    _field(address, tr('العنوان بالتفصيل'), icon: Icons.home_work_outlined, lines: 2, err: _err('address')),
                  ]),
                ),
              ]),
      ),
      bottomNavigationBar: !loaded
          ? null
          : Container(
              decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: SG.line))),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: SgButton(tr('حفظ'), height: 54, loading: busy, onPressed: busy ? null : () => _save()),
                ),
              ),
            ),
    );
  }
}
