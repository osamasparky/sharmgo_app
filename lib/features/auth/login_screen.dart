import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_colors.dart';
import '../../core/localization/locale_provider.dart';
import '../../core/widgets/custom_button.dart';
import 'auth_provider.dart';
import 'widgets/country_code_picker.dart';
import '../booking/data/booking_repository.dart';

class LoginScreen extends ConsumerStatefulWidget {
  final String? initialEmail;
  final String? initialPassword;
  final bool autoLogin;

  const LoginScreen({
    super.key,
    this.initialEmail,
    this.initialPassword,
    this.autoLogin = false,
  });

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  // 0: Email, 1: Phone
  int _loginTab = 0;

  // Controllers for Email Login
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _rememberMe = false;

  // Controllers & State for Phone Login
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  CountryCodeModel _selectedCountry = kDefaultCountry;
  bool _otpSent = false;
  String? _phoneError;
  int _resendCountdown = 60;
  Timer? _resendTimer;

  @override
  void initState() {
    super.initState();
    if (widget.initialEmail != null && widget.initialEmail!.isNotEmpty) {
      _emailController.text = widget.initialEmail!;
    }
    if (widget.initialPassword != null && widget.initialPassword!.isNotEmpty) {
      _passwordController.text = widget.initialPassword!;
    }
    if (widget.autoLogin &&
        widget.initialEmail != null &&
        widget.initialPassword != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final isAr = ref.read(localeProvider).languageCode == 'ar';
          _handleEmailLogin(isAr);
        }
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    _resendTimer?.cancel();
    super.dispose();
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

  void _handleEmailLogin(bool isAr) async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'يرجى إدخال البريد الإلكتروني وكلمة المرور'
                : 'Please enter your email and password',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final success =
        await ref.read(authProvider.notifier).login(email, password);
    if (success && mounted) {
      ref.invalidate(bookingHistoryProvider(''));
      ref.invalidate(myTicketsProvider);
      context.go('/home');
    } else if (mounted) {
      final error = ref.read(authProvider).errorMessage;
      final isEmailNotVerified = error != null &&
          (error.contains('التحقق') || error.toLowerCase().contains('verify'));

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error ??
                (isAr
                    ? 'فشل تسجيل الدخول، يرجى التأكد من البيانات'
                    : 'Login failed, please verify your credentials'),
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
          duration: Duration(seconds: isEmailNotVerified ? 8 : 4),
          action: isEmailNotVerified
              ? SnackBarAction(
                  label: isAr ? 'إعادة الإرسال' : 'Resend',
                  textColor: Colors.white,
                  onPressed: () async {
                    final msg = await ref
                        .read(authProvider.notifier)
                        .resendVerificationEmail(email);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            msg ??
                                (isAr
                                    ? 'تم إرسال رابط التحقق'
                                    : 'Verification link sent'),
                            style: GoogleFonts.cairo(),
                          ),
                          backgroundColor: AppColors.success,
                        ),
                      );
                    }
                  },
                )
              : null,
        ),
      );
    }
  }

  void _handleSendPhoneOtp(bool isAr) async {
    final rawPhone = _phoneController.text.trim();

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
          purpose: 'login',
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
                ? 'تم إرسال رمز التحقق بنجاح إلى هاتفك'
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

  void _handleVerifyPhoneLogin(bool isAr) async {
    final rawPhone = _phoneController.text.trim();
    final code = _otpController.text.trim();

    if (code.isEmpty || code.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'يرجى إدخال رمز التحقق المكون من 6 أرقام'
                : 'Please enter the 6-digit verification code',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final formatted = _normalizePhone(rawPhone);
    final success = await ref.read(authProvider.notifier).loginWithPhone(
          phone: formatted,
          code: code,
        );

    if (success && mounted) {
      ref.invalidate(bookingHistoryProvider(''));
      ref.invalidate(myTicketsProvider);
      context.go('/home');
    } else if (mounted) {
      final error = ref.read(authProvider).errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error ?? (isAr ? 'رمز التحقق غير صحيح' : 'Invalid code'),
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentLocale = ref.watch(localeProvider);
    final isAr = currentLocale.languageCode == 'ar';
    final authState = ref.watch(authProvider);

    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final inputBg = isDark ? const Color(0xFF14191F) : const Color(0xFFF7F3FB);
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textMuted =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor:
            isDark ? AppColors.darkBackground : AppColors.lightBackground,
        body: SingleChildScrollView(
          child: Column(
            children: [
              // 1. Heritage Photo Hero Section
              Stack(
                children: [
                  SizedBox(
                    height: 270,
                    width: double.infinity,
                    child: Image.asset(
                      'assets/images/home_hero_bg.jpg',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Image.network(
                        'https://images.unsplash.com/photo-1590073844006-33379778ae09?w=1200&q=85',
                        fit: BoxFit.cover,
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
                            Colors.black.withValues(alpha: 0.20),
                            const Color(0xFF0E0B12).withValues(alpha: 0.60),
                            (isDark
                                    ? const Color(0xFF0E0B12)
                                    : const Color(0xFFF1ECF5))
                                .withValues(alpha: 0.98),
                          ],
                          stops: const [0.0, 0.55, 1.0],
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.black.withValues(alpha: 0.3),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.2),
                                  ),
                                ),
                                padding: const EdgeInsets.all(6),
                                child: Image.asset(
                                  'assets/images/modeef_gem_logo.png',
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => const Icon(
                                    Icons.diamond_outlined,
                                    color: AppColors.accentGold,
                                    size: 24,
                                  ),
                                ),
                              ),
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
                          const SizedBox(height: 24),
                          Text(
                            isAr ? 'تسجيل الدخول' : 'Sign In',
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
                                ? 'أهلاً بعودتك إلى مُضيف'
                                : 'Welcome back to Modeefe',
                            style: GoogleFonts.cairo(
                              fontSize: 14,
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Segmented Switch [البريد الإلكتروني | الهاتف] (Matching Screenshot 1 & 2)
                      _buildAuthModeTabs(
                          isAr: isAr,
                          isDark: isDark,
                          cardBorder: cardBorder,
                          inputBg: inputBg,
                          textMuted: textMuted),
                      const SizedBox(height: 22),

                      // If Phone Login is selected
                      if (_loginTab == 1) ...[
                        // Error banner if any (Matching Screenshot 2)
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

                        // Phone Input Field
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

                        // If OTP was sent
                        if (_otpSent) ...[
                          const SizedBox(height: 14),
                          _buildInputField(
                            context: context,
                            controller: _otpController,
                            label: isAr ? 'رمز التحقق' : 'Verification Code',
                            hint: '••••••',
                            icon: Icons.vpn_key_outlined,
                            keyboardType: TextInputType.number,
                          ),
                          const SizedBox(height: 10),

                          // Row: Sent info and Resend timer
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
                                  onTap: () => _handleSendPhoneOtp(isAr),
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
                                    ? 'تغيير رقم الهاتف'
                                    : 'Change Phone Number',
                                style: GoogleFonts.cairo(
                                  color: AppColors.accentGold,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 22),

                        // Submit Button (Send Code or Login)
                        CustomButton(
                          text: _otpSent
                              ? (isAr ? 'تسجيل الدخول' : 'Sign In')
                              : (isAr ? 'إرسال الرمز' : 'Send Code'),
                          isLoading: authState.isLoading,
                          onPressed: () {
                            if (_otpSent) {
                              _handleVerifyPhoneLogin(isAr);
                            } else {
                              _handleSendPhoneOtp(isAr);
                            }
                          },
                        ),
                      ] else ...[
                        // Email Field
                        _buildInputField(
                          context: context,
                          controller: _emailController,
                          label: isAr ? 'البريد الإلكتروني' : 'Email Address',
                          hint: 'name@example.com',
                          icon: Icons.mail_outline_rounded,
                          keyboardType: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 14),

                        // Password Field
                        _buildInputField(
                          context: context,
                          controller: _passwordController,
                          label: isAr ? 'كلمة المرور' : 'Password',
                          hint: '••••••••',
                          icon: Icons.lock_outline_rounded,
                          isPassword: true,
                          obscureText: _obscurePassword,
                          onToggleVisibility: () => setState(
                              () => _obscurePassword = !_obscurePassword),
                        ),
                        const SizedBox(height: 12),

                        // Remember Me & Forgot Password Row (Matching Screenshot 1)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            GestureDetector(
                              onTap: () =>
                                  setState(() => _rememberMe = !_rememberMe),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: Checkbox(
                                      value: _rememberMe,
                                      onChanged: (val) => setState(
                                          () => _rememberMe = val ?? false),
                                      activeColor: AppColors.primaryMauve,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(4)),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    isAr ? 'تذكرني' : 'Remember me',
                                    style: GoogleFonts.cairo(
                                      color: textPrimary,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            GestureDetector(
                              onTap: () => context.push('/forgot-password'),
                              child: Text(
                                isAr ? 'نسيت كلمة المرور؟' : 'Forgot Password?',
                                style: GoogleFonts.cairo(
                                  color: const Color(0xFF00ADB5),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),

                        // Primary Submit Button
                        CustomButton(
                          text: isAr ? 'تسجيل الدخول' : 'Sign In',
                          isLoading: authState.isLoading,
                          onPressed: () => _handleEmailLogin(isAr),
                        ),
                      ],

                      const SizedBox(height: 24),

                      // Don't have an account link (Matching Screenshot 2)
                      Center(
                        child: GestureDetector(
                          onTap: () => context.go('/register'),
                          child: RichText(
                            text: TextSpan(
                              style: GoogleFonts.cairo(fontSize: 13.5),
                              children: [
                                TextSpan(
                                  text: isAr
                                      ? 'ليس لديك حساب؟ '
                                      : "Don't have an account? ",
                                  style: TextStyle(color: textMuted),
                                ),
                                TextSpan(
                                  text: isAr ? 'أنشئ حساباً جديداً' : 'Sign Up',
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

              // 3. Continue as Guest Link
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 28),
                  child: TextButton.icon(
                    onPressed: () => context.go('/home'),
                    icon: Icon(
                      isAr
                          ? Icons.arrow_back_ios_rounded
                          : Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: textMuted,
                    ),
                    label: Text(
                      isAr ? 'المتابعة كزائر' : 'Continue as Guest',
                      style: GoogleFonts.cairo(
                        color: textMuted,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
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
                _loginTab = 0;
                _phoneError = null;
              }),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: _loginTab == 0
                      ? (isDark
                          ? const Color(0xFF0E383D)
                          : const Color(0xFFE2F3F4))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: _loginTab == 0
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
                        color: _loginTab == 0
                            ? (isDark ? Colors.white : const Color(0xFF005A60))
                            : textMuted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isAr ? 'البريد الإلكتروني' : 'Email',
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: _loginTab == 0
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: _loginTab == 0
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
                _loginTab = 1;
                _phoneError = null;
              }),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: _loginTab == 1
                      ? (isDark
                          ? const Color(0xFF0E383D)
                          : const Color(0xFFE2F3F4))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: _loginTab == 1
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
                        color: _loginTab == 1
                            ? (isDark ? Colors.white : const Color(0xFF005A60))
                            : textMuted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isAr ? 'الهاتف' : 'Phone',
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: _loginTab == 1
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: _loginTab == 1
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
    required BuildContext context,
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool isPassword = false,
    bool obscureText = false,
    VoidCallback? onToggleVisibility,
    TextInputType keyboardType = TextInputType.text,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inputBg = isDark ? const Color(0xFF14191F) : const Color(0xFFF7F3FB);
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textMuted =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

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
            border: Border.all(color: borderColor),
          ),
          child: TextField(
            controller: controller,
            obscureText: obscureText,
            keyboardType: keyboardType,
            style: GoogleFonts.cairo(color: textPrimary, fontSize: 14),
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
}
