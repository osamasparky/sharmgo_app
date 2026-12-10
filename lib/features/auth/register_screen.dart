import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/localization/locale_provider.dart';
import '../../core/widgets/custom_button.dart';
import '../booking/data/booking_repository.dart';
import 'auth_provider.dart';
import 'widgets/country_code_picker.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  // 0: Email, 1: Phone
  int _registerTab = 0; // Default to Email registration

  // Common / Shared Controllers
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();

  // Email Register Specific
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  // Phone Register Specific
  final _otpController = TextEditingController();
  CountryCodeModel _selectedCountry = kDefaultCountry;
  bool _otpSent = false;
  String? _phoneError;
  int _resendCountdown = 60;
  Timer? _resendTimer;

  // Terms & Privacy
  bool _agreedToTerms = false;
  bool _termsError = false;
  late final TapGestureRecognizer _termsRecognizer;

  @override
  void initState() {
    super.initState();
    _termsRecognizer = TapGestureRecognizer()
      ..onTap = _openTermsAndPrivacyPolicy;
  }

  @override
  void dispose() {
    _termsRecognizer.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    _resendTimer?.cancel();
    super.dispose();
  }

  Future<void> _openTermsAndPrivacyPolicy() async {
    final uri = Uri.parse('https://modeef-e.com/page/terms-and-privacy-policy');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri);
      }
    } catch (e) {
      debugPrint('Error launching terms URL: $e');
    }
  }

  String _normalizePhone(String raw) {
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    final dialDigits = _selectedCountry.dialCode.replaceAll('+', '');
    if (digits.startsWith(dialDigits)) {
      digits = digits.substring(dialDigits.length);
    }
    if (digits.startsWith('0')) digits = digits.substring(1);
    return '${_selectedCountry.dialCode}$digits';
  }

  bool _isValidPhone(String raw) {
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    final dialDigits = _selectedCountry.dialCode.replaceAll('+', '');
    if (digits.startsWith(dialDigits)) {
      digits = digits.substring(dialDigits.length);
    }
    if (digits.startsWith('0')) digits = digits.substring(1);

    if (_selectedCountry.dialCode == '+966') {
      return digits.length == 9 && digits.startsWith('5');
    }
    return digits.length >= 7 && digits.length <= 13;
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendCountdown = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCountdown > 1) {
        setState(() => _resendCountdown--);
      } else {
        setState(() => _resendCountdown = 0);
        timer.cancel();
      }
    });
  }

  // Handle Email Register
  void _handleEmailRegister(bool isAr) async {
    if (!_formKey.currentState!.validate()) return;

    if (!_agreedToTerms) {
      setState(() => _termsError = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'يرجى الموافقة على الشروط وسياسة الخصوصية للمتابعة'
                : 'Please agree to the Terms & Privacy Policy to continue',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final rawPhone = _phoneController.text.trim();

    if (rawPhone.isNotEmpty && !_isValidPhone(rawPhone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? (_selectedCountry.dialCode == '+966'
                    ? 'يرجى إدخال رقم هاتف سعودي صحيح يبدأ بـ 5 ويتكون من 9 أرقام'
                    : 'يرجى إدخال رقم هاتف صحيح')
                : (_selectedCountry.dialCode == '+966'
                    ? 'Please enter a valid 9-digit Saudi phone starting with 5'
                    : 'Please enter a valid phone number'),
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final formattedPhone =
        rawPhone.isNotEmpty ? _normalizePhone(rawPhone) : '';

    final success = await ref.read(authProvider.notifier).register({
      'first_name': _firstNameController.text.trim(),
      'last_name': _lastNameController.text.trim(),
      'email': email,
      'password': password,
      'phone': formattedPhone,
      'term': 1,
    });

    if (success && mounted) {
      ref.invalidate(bookingHistoryProvider(''));
      ref.invalidate(myTicketsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم إنشاء الحساب بنجاح! جاري تسجيل الدخول...'
                : 'Account created successfully! Logging in...',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.success,
          duration: const Duration(seconds: 2),
        ),
      );
      context.go(
        '/login',
        extra: {
          'email': email,
          'password': password,
          'autoLogin': true,
        },
      );
    } else if (mounted) {
      final error = ref.read(authProvider).errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error ?? (isAr ? 'فشل إنشاء الحساب' : 'Registration failed'),
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  // Handle Send OTP for Phone Register
  void _handleSendPhoneRegisterOtp(bool isAr) async {
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final rawPhone = _phoneController.text.trim();

    if (firstName.isEmpty || lastName.isEmpty) {
      setState(() {
        _phoneError = isAr
            ? 'يرجى إدخال الاسم الأول واسم العائلة'
            : 'Please enter your first and last name';
      });
      return;
    }

    if (!_isValidPhone(rawPhone)) {
      setState(() {
        _phoneError = isAr
            ? (_selectedCountry.dialCode == '+966'
                ? 'يرجى إدخال رقم هاتف سعودي صحيح يبدأ بـ 5 ويتكون من 9 أرقام'
                : 'يرجى إدخال رقم هاتف صحيح')
            : (_selectedCountry.dialCode == '+966'
                ? 'Please enter a valid 9-digit Saudi phone starting with 5'
                : 'Please enter a valid phone number');
      });
      return;
    }

    setState(() => _phoneError = null);
    final formatted = _normalizePhone(rawPhone);

    final res = await ref.read(authProvider.notifier).sendOtp(
          phone: formatted,
          purpose: 'register',
        );

    if (res != null && mounted) {
      setState(() {
        _otpSent = true;
        _phoneError = null;
      });
      _startResendTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم إرسال رمز التحقق إلى هاتفك'
                : 'Verification code sent to your phone',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } else if (mounted) {
      final error = ref.read(authProvider).errorMessage;
      setState(() {
        _phoneError = error ??
            (isAr
                ? 'تعذر إرسال رمز التحقق'
                : 'Failed to send verification code');
      });
    }
  }

  // Handle Verify & Create Account with Phone
  void _handleVerifyAndCreateAccount(bool isAr) async {
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final rawPhone = _phoneController.text.trim();
    final email = _emailController.text.trim();
    final code = _otpController.text.trim();

    if (code.isEmpty || code.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'يرجى إدخال رمز التحقق'
                : 'Please enter the verification code',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (!_agreedToTerms) {
      setState(() => _termsError = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'يرجى الموافقة على الشروط وسياسة الخصوصية للمتابعة'
                : 'Please agree to the Terms & Privacy Policy to continue',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final formatted = _normalizePhone(rawPhone);
    final success = await ref.read(authProvider.notifier).registerWithPhone(
          phone: formatted,
          code: code,
          firstName: firstName,
          lastName: lastName,
          email: email.isNotEmpty ? email : null,
        );

    if (success && mounted) {
      ref.invalidate(bookingHistoryProvider(''));
      ref.invalidate(myTicketsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم إنشاء الحساب وتسجيل الدخول بنجاح! مرحباً بك'
                : 'Account created and signed in successfully! Welcome',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.success,
        ),
      );
      context.go('/home');
    } else if (mounted) {
      final error = ref.read(authProvider).errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error ?? (isAr ? 'فشل إنشاء الحساب' : 'Registration failed'),
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final currentLocale = ref.watch(localeProvider);
    final isAr = currentLocale.languageCode == 'ar';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textMuted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final inputBg = isDark ? const Color(0xFF14191F) : const Color(0xFFF7F4F9);

    return Scaffold(
      backgroundColor: bg,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: SingleChildScrollView(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Hero Header Banner
              Stack(
                children: [
                  SizedBox(
                    height: 250,
                    width: double.infinity,
                    child: Image.asset(
                      'assets/images/login_hero_bg.jpg',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF281C30), Color(0xFF130E18)],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            const Color(0xFF654D71).withValues(alpha: 0.65),
                            const Color(0xFF23162C).withValues(alpha: 0.85),
                            bg,
                          ],
                          stops: const [0.0, 0.6, 1.0],
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              GestureDetector(
                                onTap: () {
                                  if (Navigator.of(context).canPop()) {
                                    Navigator.of(context).pop();
                                  } else {
                                    context.go('/login');
                                  }
                                },
                                child: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.3),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.2),
                                    ),
                                  ),
                                  child: const Icon(Icons.arrow_back_ios_new,
                                      color: Colors.white, size: 16),
                                ),
                              ),
                              const Spacer(),
                              GestureDetector(
                                onTap: () => ref
                                    .read(localeProvider.notifier)
                                    .toggleLocale(),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.2),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.language,
                                          color: Colors.white, size: 14),
                                      const SizedBox(width: 6),
                                      Text(
                                        isAr ? 'English' : 'العربية',
                                        style: GoogleFonts.cairo(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Text(
                            isAr ? 'إنشاء حساب' : 'Create Account',
                            style: GoogleFonts.cairo(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isAr
                                ? 'انضم إلى مُضيف وابدأ رحلتك'
                                : 'Join Modeefe and start your journey',
                            style: GoogleFonts.cairo(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w400,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // 2. Auth Card
              Transform.translate(
                offset: const Offset(0, -18),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: cardBorder, width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black
                            .withValues(alpha: isDark ? 0.35 : 0.08),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Segmented Switch [البريد الإلكتروني | الهاتف] (Matching Screenshot 3)
                        _buildAuthModeTabs(
                          isAr: isAr,
                          isDark: isDark,
                          cardBorder: cardBorder,
                          inputBg: inputBg,
                          textMuted: textMuted,
                        ),

                        const SizedBox(height: 22),

                        // If Phone Register is selected (Matching Screenshot 3)
                        if (_registerTab == 1) ...[
                          // Error banner if any
                          if (_phoneError != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2A151D),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                    color: const Color(0xFF5A1D2B), width: 1.2),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.info_outline_rounded,
                                      color: Color(0xFFFF7A8A), size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _phoneError!,
                                      style: GoogleFonts.cairo(
                                        color: const Color(0xFFFF7A8A),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          // First Name & Last Name (Side by Side)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _buildInputField(
                                  controller: _firstNameController,
                                  label: isAr ? 'الاسم الأول' : 'First Name',
                                  hint: isAr ? 'سعود' : 'Saud',
                                  icon: Icons.person_outline_rounded,
                                  isDark: isDark,
                                  cardBorder: cardBorder,
                                  inputBg: inputBg,
                                  textPrimary: textPrimary,
                                  textMuted: textMuted,
                                  readOnly: _otpSent,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildInputField(
                                  controller: _lastNameController,
                                  label: isAr ? 'اسم العائلة' : 'Last Name',
                                  hint: isAr ? 'العتيبي' : 'Alotaibi',
                                  icon: Icons.person_outline_rounded,
                                  isDark: isDark,
                                  cardBorder: cardBorder,
                                  inputBg: inputBg,
                                  textPrimary: textPrimary,
                                  textMuted: textMuted,
                                  readOnly: _otpSent,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Phone Field
                          PhoneInputField(
                            controller: _phoneController,
                            label: isAr ? 'الهاتف' : 'Phone',
                            isAr: isAr,
                            isDark: isDark,
                            cardBorder: cardBorder,
                            inputBg: inputBg,
                            textPrimary: textPrimary,
                            textMuted: textMuted,
                            isReadOnly: _otpSent,
                            selectedCountry: _selectedCountry,
                            onCountryChanged: (c) =>
                                setState(() => _selectedCountry = c),
                          ),
                          const SizedBox(height: 14),

                          // Email (Optional)
                          _buildInputField(
                            controller: _emailController,
                            label: isAr
                                ? 'البريد الإلكتروني (اختياري)'
                                : 'Email (Optional)',
                            hint: 'name@example.com',
                            icon: Icons.mail_outline_rounded,
                            keyboardType: TextInputType.emailAddress,
                            isDark: isDark,
                            cardBorder: cardBorder,
                            inputBg: inputBg,
                            textPrimary: textPrimary,
                            textMuted: textMuted,
                            readOnly: _otpSent,
                          ),

                          // If OTP was sent
                          if (_otpSent) ...[
                            const SizedBox(height: 14),
                            _buildInputField(
                              controller: _otpController,
                              label: isAr ? 'رمز التحقق' : 'Verification Code',
                              hint: '••••••',
                              icon: Icons.vpn_key_outlined,
                              keyboardType: TextInputType.number,
                              isDark: isDark,
                              cardBorder: cardBorder,
                              inputBg: inputBg,
                              textPrimary: textPrimary,
                              textMuted: textMuted,
                            ),
                            const SizedBox(height: 10),

                            // Row: Sent info and Resend timer (Matching Screenshot 3)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${isAr ? 'تم إرسال الرمز إلى' : 'Code sent to'} ${_normalizePhone(_phoneController.text)}',
                                  style: GoogleFonts.cairo(
                                      color: textMuted, fontSize: 11),
                                ),
                                if (_resendCountdown > 0)
                                  Text(
                                    '${isAr ? 'إعادة الإرسال بعد' : 'Resend in'} $_resendCountdown ${isAr ? 'ث' : 's'}',
                                    style: GoogleFonts.cairo(
                                      color: textMuted,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  )
                                else
                                  GestureDetector(
                                    onTap: () =>
                                        _handleSendPhoneRegisterOtp(isAr),
                                    child: Text(
                                      isAr ? 'إعادة الإرسال' : 'Resend Code',
                                      style: GoogleFonts.cairo(
                                        color: const Color(0xFF00ADB5),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Align(
                              alignment: isAr
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _otpSent = false;
                                    _otpController.clear();
                                    _phoneError = null;
                                  });
                                },
                                child: Text(
                                  isAr
                                      ? 'تعديل البيانات أو رقم الهاتف'
                                      : 'Edit info or phone number',
                                  style: GoogleFonts.cairo(
                                    color: AppColors.accentGold,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],

                          const SizedBox(height: 16),

                          // Terms and Conditions Checkbox
                          _buildTermsCheckbox(
                              isAr: isAr, textPrimary: textPrimary),

                          const SizedBox(height: 22),

                          // Submit Button (Send Code or Verify & Create Account)
                          CustomButton(
                            text: _otpSent
                                ? (isAr
                                    ? 'تحقق وأنشئ الحساب'
                                    : 'Verify & Create Account')
                                : (isAr
                                    ? 'إرسال رمز التحقق'
                                    : 'Send Verification Code'),
                            isLoading: authState.isLoading,
                            onPressed: () {
                              if (_otpSent) {
                                _handleVerifyAndCreateAccount(isAr);
                              } else {
                                _handleSendPhoneRegisterOtp(isAr);
                              }
                            },
                          ),
                        ] else ...[
                          // First Name & Last Name
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _buildInputField(
                                  controller: _firstNameController,
                                  label: isAr ? 'الاسم الأول' : 'First Name',
                                  hint: isAr ? 'سعود' : 'Saud',
                                  icon: Icons.person_outline_rounded,
                                  isDark: isDark,
                                  cardBorder: cardBorder,
                                  inputBg: inputBg,
                                  textPrimary: textPrimary,
                                  textMuted: textMuted,
                                  validator: (v) =>
                                      v == null || v.trim().isEmpty
                                          ? (isAr ? 'مطلوب' : 'Required')
                                          : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildInputField(
                                  controller: _lastNameController,
                                  label: isAr ? 'اسم العائلة' : 'Last Name',
                                  hint: isAr ? 'العتيبي' : 'Alotaibi',
                                  icon: Icons.person_outline_rounded,
                                  isDark: isDark,
                                  cardBorder: cardBorder,
                                  inputBg: inputBg,
                                  textPrimary: textPrimary,
                                  textMuted: textMuted,
                                  validator: (v) =>
                                      v == null || v.trim().isEmpty
                                          ? (isAr ? 'مطلوب' : 'Required')
                                          : null,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Email
                          _buildInputField(
                            controller: _emailController,
                            label: isAr ? 'البريد الإلكتروني' : 'Email Address',
                            hint: 'name@example.com',
                            icon: Icons.alternate_email_rounded,
                            keyboardType: TextInputType.emailAddress,
                            isDark: isDark,
                            cardBorder: cardBorder,
                            inputBg: inputBg,
                            textPrimary: textPrimary,
                            textMuted: textMuted,
                            validator: (v) => v == null || !v.contains('@')
                                ? (isAr ? 'بريد غير صحيح' : 'Invalid email')
                                : null,
                          ),
                          const SizedBox(height: 14),

                          // Phone Field with Country Code Picker
                          PhoneInputField(
                            controller: _phoneController,
                            label: isAr ? 'رقم الهاتف' : 'Phone Number',
                            isAr: isAr,
                            isDark: isDark,
                            cardBorder: cardBorder,
                            inputBg: inputBg,
                            textPrimary: textPrimary,
                            textMuted: textMuted,
                            selectedCountry: _selectedCountry,
                            onCountryChanged: (c) =>
                                setState(() => _selectedCountry = c),
                          ),
                          const SizedBox(height: 14),

                          // Password
                          _buildInputField(
                            controller: _passwordController,
                            label: isAr ? 'كلمة المرور' : 'Password',
                            hint: '••••••••',
                            icon: Icons.lock_outline_rounded,
                            isPassword: true,
                            obscureText: _obscurePassword,
                            onToggleVisibility: () => setState(
                                () => _obscurePassword = !_obscurePassword),
                            isDark: isDark,
                            cardBorder: cardBorder,
                            inputBg: inputBg,
                            textPrimary: textPrimary,
                            textMuted: textMuted,
                            validator: (v) => v == null || v.length < 6
                                ? (isAr
                                    ? 'كلمة المرور قصيرة (6 محارف على الأقل)'
                                    : 'Password too short (min 6 chars)')
                                : null,
                          ),

                          const SizedBox(height: 16),

                          // Terms and Conditions Checkbox
                          _buildTermsCheckbox(
                              isAr: isAr, textPrimary: textPrimary),

                          const SizedBox(height: 24),

                          // Primary Submit Button
                          CustomButton(
                            text: isAr ? 'إنشاء حساب جديد' : 'Create Account',
                            isLoading: authState.isLoading,
                            onPressed: () => _handleEmailRegister(isAr),
                          ),
                        ],

                        const SizedBox(height: 24),

                        // Login Link
                        Center(
                          child: GestureDetector(
                            onTap: () => context.go('/login'),
                            child: RichText(
                              text: TextSpan(
                                style: GoogleFonts.cairo(fontSize: 13.5),
                                children: [
                                  TextSpan(
                                    text: isAr
                                        ? 'لديك حساب بالفعل؟ '
                                        : 'Already have an account? ',
                                    style: TextStyle(color: textMuted),
                                  ),
                                  TextSpan(
                                    text: isAr ? 'تسجيل الدخول' : 'Sign In',
                                    style: const TextStyle(
                                      color: Color(0xFF00ADB5),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAuthModeTabs({
    required bool isAr,
    required bool isDark,
    required Color cardBorder,
    required Color inputBg,
    required Color textMuted,
  }) {
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: inputBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        children: [
          // 1. Email Tab
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _registerTab = 0;
                _phoneError = null;
              }),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: _registerTab == 0
                      ? (isDark
                          ? const Color(0xFF0E383D)
                          : const Color(0xFFE2F3F4))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: _registerTab == 0
                      ? Border.all(
                          color: const Color(0xFF00A2AE).withValues(alpha: 0.6),
                          width: 1.2)
                      : null,
                ),
                child: Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.mail_outline_rounded,
                        size: 17,
                        color: _registerTab == 0
                            ? (isDark ? Colors.white : const Color(0xFF005A60))
                            : textMuted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isAr ? 'البريد الإلكتروني' : 'Email',
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: _registerTab == 0
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: _registerTab == 0
                              ? (isDark
                                  ? Colors.white
                                  : const Color(0xFF005A60))
                              : textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),

          // 2. Phone Tab
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _registerTab = 1;
                _phoneError = null;
              }),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: _registerTab == 1
                      ? (isDark
                          ? const Color(0xFF0E383D)
                          : const Color(0xFFE2F3F4))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: _registerTab == 1
                      ? Border.all(
                          color: const Color(0xFF00A2AE).withValues(alpha: 0.6),
                          width: 1.2)
                      : null,
                ),
                child: Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.phone_iphone_rounded,
                        size: 17,
                        color: _registerTab == 1
                            ? (isDark ? Colors.white : const Color(0xFF005A60))
                            : textMuted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isAr ? 'الهاتف' : 'Phone',
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: _registerTab == 1
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: _registerTab == 1
                              ? (isDark
                                  ? Colors.white
                                  : const Color(0xFF005A60))
                              : textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required bool isDark,
    required Color cardBorder,
    required Color inputBg,
    required Color textPrimary,
    required Color textMuted,
    bool isPassword = false,
    bool obscureText = false,
    bool readOnly = false,
    VoidCallback? onToggleVisibility,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.cairo(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: inputBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cardBorder),
          ),
          child: TextFormField(
            controller: controller,
            obscureText: obscureText,
            readOnly: readOnly,
            keyboardType: keyboardType,
            style: GoogleFonts.cairo(color: textPrimary, fontSize: 14),
            validator: validator,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: GoogleFonts.cairo(color: textMuted, fontSize: 13),
              prefixIcon: Icon(icon, color: textMuted, size: 20),
              suffixIcon: isPassword
                  ? IconButton(
                      icon: Icon(
                        obscureText
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: textMuted,
                        size: 20,
                      ),
                      onPressed: onToggleVisibility,
                    )
                  : null,
              border: InputBorder.none,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTermsCheckbox({
    required bool isAr,
    required Color textPrimary,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: _agreedToTerms,
                onChanged: (val) {
                  setState(() {
                    _agreedToTerms = val ?? false;
                    if (_agreedToTerms) _termsError = false;
                  });
                },
                activeColor: const Color(0xFF00ADB5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: RichText(
                text: TextSpan(
                  style: GoogleFonts.cairo(
                    fontSize: 12.5,
                    color: _termsError ? AppColors.error : textPrimary,
                  ),
                  children: [
                    TextSpan(
                      text: isAr
                          ? 'لقد قرأت ووافقت على '
                          : 'I have read and agree to the ',
                    ),
                    TextSpan(
                      text: isAr
                          ? 'الشروط وسياسة الخصوصية'
                          : 'Terms & Privacy Policy',
                      recognizer: _termsRecognizer,
                      style: GoogleFonts.cairo(
                        color: const Color(0xFF00ADB5),
                        fontWeight: FontWeight.bold,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (_termsError)
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 32, left: 32),
            child: Text(
              isAr
                  ? 'يجب الموافقة على الشروط وسياسة الخصوصية للمتابعة'
                  : 'You must agree to the Terms & Privacy Policy',
              style: GoogleFonts.cairo(
                color: AppColors.error,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}
