import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:modeef/core/errors/failure.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/locale_provider.dart';
import '../../core/widgets/empty_state_view.dart';
import '../../core/widgets/saudi_riyal_symbol.dart';
import '../auth/auth_provider.dart';
import '../booking/data/payment_gateways_provider.dart';
import '../cart/data/cart_repository.dart';

class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({super.key});

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  final TextEditingController _couponController = TextEditingController();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  String _paymentMethod = 'moyasar';
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initCustomerInfo();
    });
  }

  void _initCustomerInfo() {
    final user = ref.read(authProvider).user;
    if (user != null) {
      if (_firstNameController.text.isEmpty && user.firstName != null) {
        _firstNameController.text = user.firstName!;
      }
      if (_lastNameController.text.isEmpty && user.lastName != null) {
        _lastNameController.text = user.lastName!;
      }
      if (_firstNameController.text.isEmpty && user.name != null) {
        final parts = user.name!.trim().split(' ');
        _firstNameController.text = parts.first;
        if (parts.length > 1 && _lastNameController.text.isEmpty) {
          _lastNameController.text = parts.sublist(1).join(' ');
        }
      }
      if (_emailController.text.isEmpty && user.email.isNotEmpty) {
        _emailController.text = user.email;
      }
      if (_phoneController.text.isEmpty && user.phone != null) {
        _phoneController.text = user.phone!;
      }
    }
  }

  @override
  void dispose() {
    _couponController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _showValidationSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.cairo(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleCheckout() async {
    final authState = ref.read(authProvider);
    final isAr = ref.read(localeProvider).languageCode == 'ar';

    if (!authState.isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'يرجى تسجيل الدخول أولاً لإتمام الطلب'
                : 'Please sign in first to complete your order',
            style: GoogleFonts.cairo(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          backgroundColor: AppColors.primaryMauve,
          action: SnackBarAction(
            label: isAr ? 'تسجيل الدخول' : 'Sign In',
            textColor: AppColors.accentGold,
            onPressed: () => context.push('/login'),
          ),
        ),
      );
      context.push('/login');
      return;
    }

    final cartState = ref.read(cartNotifierProvider);
    final amount = cartState.total;
    if (amount <= 0 || cartState.items.isEmpty) return;

    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final address = _addressController.text.trim();
    final note = _noteController.text.trim();

    // 1. First & Last name validation
    if (firstName.isEmpty || lastName.isEmpty) {
      _showValidationSnackBar(
        isAr
            ? 'يرجى إدخال الاسم الأول واسم العائلة'
            : 'Please enter your first and last name',
      );
      return;
    }

    // 2. Phone validation
    if (phone.isEmpty) {
      _showValidationSnackBar(
        isAr ? 'يرجى إدخال رقم الجوال' : 'Please enter your phone number',
      );
      return;
    }

    // 3. Email validation
    if (email.isEmpty || !email.contains('@')) {
      _showValidationSnackBar(
        isAr
            ? 'يرجى إدخال بريد إلكتروني صحيح'
            : 'Please enter a valid email address',
      );
      return;
    }

    // 4. Address validation:
    // الزامي فقط في حالة انه طلب منتج من المتجر وليست رحله
    if (cartState.hasShopProduct && address.isEmpty) {
      _showValidationSnackBar(
        isAr
            ? 'يرجى إدخال عنوان التوصيل لاستلام منتجات المتجر'
            : 'Please enter delivery address for store items',
      );
      return;
    }

    // Show sleek payment method selection sheet
    final chosenGatewayId = await _showPaymentMethodSheet(
      isAr: isAr,
      hasShopProduct: cartState.hasShopProduct,
    );
    if (!mounted || chosenGatewayId == null) return;

    final visibleGateways = ref.read(visiblePaymentGatewaysProvider);
    final selectedGateway = visibleGateways.firstWhere(
      (g) => g.id == chosenGatewayId,
      orElse: () => visibleGateways.isNotEmpty
          ? visibleGateways.first
          : appPaymentGateways.first,
    );

    setState(() => _isProcessing = true);

    try {
      // API Cart Checkout Request matching endpoint:
      // POST https://staging.modeef-e.com/api/cart/checkout
      final checkoutRequest = CartCheckoutRequest(
        firstName: firstName,
        lastName: lastName,
        email: email,
        phone: phone,
        address: address.isNotEmpty ? address : null,
        note: note.isNotEmpty ? note : null,
        paymentGateway: chosenGatewayId,
        couponCode: cartState.couponCode ?? _couponController.text.trim(),
      );

      final result = await ref
          .read(cartNotifierProvider.notifier)
          .checkout(checkoutRequest);

      setState(() => _isProcessing = false);
      if (!mounted) return;

      if (result.isSuccess) {
        if (result.redirectUrl != null && result.redirectUrl!.isNotEmpty) {
          final uri = Uri.tryParse(result.redirectUrl!);
          if (uri != null) {
            try {
              await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
            } catch (_) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            }
          }
        }
        if (result.orderCode != null && result.orderCode!.isNotEmpty) {
          ref.read(cartNotifierProvider.notifier).fetchCart();
          context.push('/order-detail/${result.orderCode}');
        } else {
          _showOrderPlacedDialog(isAr: isAr, orderCode: result.orderCode);
        }
      } else {
        ref.read(cartNotifierProvider.notifier).fetchCart();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.message ??
                  (isAr
                      ? 'فشل إتمام الطلب، يرجى المحاولة لاحقاً'
                      : 'Failed to complete order'),
              style: GoogleFonts.cairo(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } catch (e) {
      setState(() => _isProcessing = false);
      if (!mounted) return;
      ref.read(cartNotifierProvider.notifier).fetchCart();
      final errorMsg = e is ServerFailure
          ? e.message
          : (isAr
              ? 'حدث خطأ أثناء إتمام الطلب، يرجى التحقق من توفر المنتجات والمحاولة مجدداً'
              : 'An error occurred during checkout, please check product availability and try again');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            errorMsg,
            style: GoogleFonts.cairo(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<String?> _showPaymentMethodSheet({
    required bool isAr,
    required bool hasShopProduct,
  }) async {
    List<PaymentGatewayItem> visibleGateways;
    try {
      visibleGateways = await ref.read(paymentGatewaysProvider.future);
    } catch (_) {
      visibleGateways = ref.read(visiblePaymentGatewaysProvider);
    }
    if (visibleGateways.isEmpty) {
      visibleGateways = ref.read(visiblePaymentGatewaysProvider);
    }

    String tempSelected = visibleGateways.any((g) => g.id == _paymentMethod)
        ? _paymentMethod
        : visibleGateways.first.id;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkCard : Colors.white;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textMuted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              20 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cardBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  isAr ? 'اختر طريقة الدفع' : 'Choose Payment Method',
                  style: GoogleFonts.cairo(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isAr
                      ? 'اختر طريقة الدفع المفضلة لديك لتأكيد الطلب'
                      : 'Select your preferred payment method to complete order',
                  style: GoogleFonts.cairo(fontSize: 12, color: textMuted),
                ),
                const SizedBox(height: 14),

                // Customer Summary Pill
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF16111C)
                        : const Color(0xFFFAF8FB),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: cardBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        hasShopProduct
                            ? Icons.local_shipping_outlined
                            : Icons.person_outline,
                        size: 18,
                        color: AppColors.primaryMauve,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}',
                              style: GoogleFonts.cairo(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: textPrimary,
                              ),
                            ),
                            if (hasShopProduct &&
                                _addressController.text.trim().isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                _addressController.text.trim(),
                                style: GoogleFonts.cairo(
                                  fontSize: 11,
                                  color: textMuted,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                ...visibleGateways.map((gw) {
                  final isSel = tempSelected == gw.id;
                  return GestureDetector(
                    onTap: () => setSheetState(() => tempSelected = gw.id),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: isSel
                            ? AppColors.accentGold.withValues(alpha: 0.12)
                            : (isDark
                                ? const Color(0xFF16111C)
                                : const Color(0xFFFAF8FB)),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSel ? AppColors.accentGold : cardBorder,
                          width: isSel ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            gw.isOffline
                                ? Icons.handshake_outlined
                                : Icons.credit_card_outlined,
                            color: isSel ? AppColors.accentGold : textPrimary,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAr ? gw.nameAr : gw.name,
                                  style: GoogleFonts.cairo(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isAr ? gw.descAr : gw.desc,
                                  style: GoogleFonts.cairo(
                                    color: textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            isSel
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: isSel ? AppColors.accentGold : textMuted,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() => _paymentMethod = tempSelected);
                      Navigator.pop(ctx, tempSelected);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryMauve,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isAr ? 'تأكيد ومتابعة الدفع' : 'Confirm & Pay',
                        style: GoogleFonts.cairo(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showOrderPlacedDialog({required bool isAr, String? orderCode}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkCard : Colors.white;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textMuted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final displayCode =
        (orderCode != null && orderCode.isNotEmpty) ? orderCode : 'ORD-98431';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Icon(Icons.check_circle_rounded,
            color: AppColors.accentGold, size: 64),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isAr ? 'تم استلام طلبك بنجاح!' : 'Order Placed Successfully!',
              style: GoogleFonts.cairo(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              isAr
                  ? 'شكراً لتسوقك من بازار مُضيف الأصيل.'
                  : 'Thank you for shopping from Modeefe Bazaar.',
              style: GoogleFonts.cairo(
                fontSize: 13,
                height: 1.5,
                color: textMuted,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),

            // Order ID Badge with wrapping and copy button
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.accentGold.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: AppColors.accentGold.withValues(alpha: 0.3)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isAr ? 'رقم الطلب' : 'Order ID',
                    style: GoogleFonts.cairo(
                      fontSize: 11,
                      color: textMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: SelectableText(
                          '#$displayCode',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cairo(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.accentGold,
                            height: 1.3,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: displayCode));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isAr
                                    ? 'تم نسخ رقم الطلب بنجاح'
                                    : 'Order ID copied to clipboard',
                                style: GoogleFonts.cairo(color: Colors.white),
                              ),
                              duration: const Duration(seconds: 2),
                              backgroundColor: AppColors.primaryMauve,
                            ),
                          );
                        },
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.copy_rounded,
                              size: 16, color: AppColors.accentGold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Center(
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                ref.read(cartNotifierProvider.notifier).clearCart();
                context.go('/home');
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryMauve,
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  isAr ? 'العودة للرئيسية' : 'Back to Home',
                  style: GoogleFonts.cairo(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    height: 1.25,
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
    required bool isAr,
    required bool isDark,
    required Color cardBorder,
    required Color textPrimary,
    required Color textMuted,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    bool isRequired = false,
  }) {
    final fieldBg = isDark ? const Color(0xFF1D1724) : const Color(0xFFF9F7FA);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: GoogleFonts.cairo(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isRequired ? AppColors.accentGold : textPrimary,
              ),
            ),
            if (isRequired) ...[
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.accentGold.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isAr ? 'مطلوب' : 'Required',
                  style: GoogleFonts.cairo(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: AppColors.accentGold,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: fieldBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isRequired
                  ? AppColors.accentGold.withValues(alpha: 0.4)
                  : cardBorder,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          child: Row(
            crossAxisAlignment: maxLines > 1
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              Padding(
                padding: EdgeInsets.only(top: maxLines > 1 ? 10 : 0),
                child: Icon(icon, size: 18, color: textMuted),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: keyboardType,
                  maxLines: maxLines,
                  textAlign: isAr ? TextAlign.right : TextAlign.left,
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    color: textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: GoogleFonts.cairo(
                      color: textMuted.withValues(alpha: 0.7),
                      fontSize: 12,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDeliveryAndCustomerCard({
    required bool isAr,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textMuted,
    required bool hasShopProduct,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryMauve.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  hasShopProduct
                      ? Icons.local_shipping_outlined
                      : Icons.person_outline_rounded,
                  color: AppColors.primaryMauve,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasShopProduct
                          ? (isAr
                              ? 'بيانات التوصيل والشحن'
                              : 'Delivery & Contact Details')
                          : (isAr
                              ? 'بيانات التواصل والتأكيد'
                              : 'Contact & Confirmation Details'),
                      style: GoogleFonts.cairo(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      hasShopProduct
                          ? (isAr
                              ? 'العنوان إلزامي لشحن منتجات المتجر إليك'
                              : 'Address is required to deliver store products')
                          : (isAr
                              ? 'لتأكيد الحجوزات وإرسال التذاكر عبر البريد'
                              : 'For booking confirmations and ticket delivery'),
                      style: GoogleFonts.cairo(
                        fontSize: 11,
                        color: textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: cardBorder, height: 1),
          const SizedBox(height: 16),

          // Name Fields
          Row(
            children: [
              Expanded(
                child: _buildInputField(
                  controller: _firstNameController,
                  label: isAr ? 'الاسم الأول *' : 'First Name *',
                  hint: isAr ? 'مثال: محمد' : 'e.g. John',
                  icon: Icons.person_outline,
                  isAr: isAr,
                  isDark: isDark,
                  cardBorder: cardBorder,
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                  isRequired: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildInputField(
                  controller: _lastNameController,
                  label: isAr ? 'اسم العائلة *' : 'Last Name *',
                  hint: isAr ? 'مثال: العتيبي' : 'e.g. Doe',
                  icon: Icons.badge_outlined,
                  isAr: isAr,
                  isDark: isDark,
                  cardBorder: cardBorder,
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                  isRequired: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Phone & Email
          _buildInputField(
            controller: _phoneController,
            label: isAr ? 'رقم الجوال *' : 'Phone Number *',
            hint: '05xxxxxxxx',
            icon: Icons.phone_android_outlined,
            keyboardType: TextInputType.phone,
            isAr: isAr,
            isDark: isDark,
            cardBorder: cardBorder,
            textPrimary: textPrimary,
            textMuted: textMuted,
            isRequired: true,
          ),
          const SizedBox(height: 12),

          _buildInputField(
            controller: _emailController,
            label: isAr ? 'البريد الإلكتروني *' : 'Email *',
            hint: 'name@example.com',
            icon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            isAr: isAr,
            isDark: isDark,
            cardBorder: cardBorder,
            textPrimary: textPrimary,
            textMuted: textMuted,
            isRequired: true,
          ),
          const SizedBox(height: 12),

          // Delivery Address (Mandatory if hasShopProduct)
          _buildInputField(
            controller: _addressController,
            label: hasShopProduct
                ? (isAr
                    ? 'عنوان التوصيل (إلزامي لمنتجات المتجر) *'
                    : 'Delivery Address (Required for store items) *')
                : (isAr
                    ? 'العنوان أو المدينة (اختياري)'
                    : 'Address or City (Optional)'),
            hint: isAr
                ? 'المدينة، الحي، اسم الشارع، رقم المبنى...'
                : 'City, district, street name...',
            icon: Icons.location_on_outlined,
            isAr: isAr,
            isDark: isDark,
            cardBorder: cardBorder,
            textPrimary: textPrimary,
            textMuted: textMuted,
            isRequired: hasShopProduct,
          ),
          const SizedBox(height: 12),

          // Notes (Always Optional)
          _buildInputField(
            controller: _noteController,
            label: isAr
                ? 'ملاحظات إضافية (اختياري)'
                : 'Additional Notes (Optional)',
            hint: isAr
                ? 'أي تعليمات خاصة بالتوصيل أو الاستلام...'
                : 'Any special delivery instructions...',
            icon: Icons.notes_outlined,
            maxLines: 2,
            isAr: isAr,
            isDark: isDark,
            cardBorder: cardBorder,
            textPrimary: textPrimary,
            textMuted: textMuted,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cartState = ref.watch(cartNotifierProvider);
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

    if (cartState.items.isEmpty) {
      return Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(
              isAr
                  ? Icons.arrow_back_ios_new_rounded
                  : Icons.arrow_back_ios_new_rounded,
              color: textPrimary,
              size: 20,
            ),
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else if (context.canPop()) {
                context.pop();
              } else {
                context.go('/home');
              }
            },
          ),
          title: Text(
            isAr ? 'السلة' : 'Shopping Cart',
            style: GoogleFonts.cairo(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
        ),
        body: EmptyStateView(
          icon: Icons.shopping_bag_outlined,
          title: isAr ? 'السلة فارغة' : 'Your Cart is Empty',
          message: isAr
              ? 'تصفح المتجر والرحلات واختر المنتجات التي تعجبك لإضافتها هنا'
              : 'Explore the bazaar & trips and add items to your cart',
          buttonText: isAr ? 'ابدأ التسوق والرحلات' : 'Explore Now',
          onButtonPressed: () => context.go('/explore'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            isAr
                ? Icons.arrow_back_ios_new_rounded
                : Icons.arrow_back_ios_new_rounded,
            color: textPrimary,
            size: 20,
          ),
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: Text(
          isAr ? 'السلة' : 'Shopping Cart',
          style: GoogleFonts.cairo(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        actions: [
          IconButton(
            icon:
                const Icon(Icons.delete_sweep_outlined, color: AppColors.error),
            tooltip: isAr ? 'إفراغ السلة' : 'Clear Cart',
            onPressed: () {
              ref.read(cartNotifierProvider.notifier).clearCart();
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                // Top Item Counter Badge
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1D1724)
                        : const Color(0xFFF9F7FA),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: cardBorder),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isAr ? 'عناصر السلة' : 'Cart Items',
                        style: GoogleFonts.cairo(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: textPrimary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.accentGold.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${cartState.totalPieces} ${isAr ? "عنصر" : "items"}',
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.accentGold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Cart Items List
                ...cartState.items.asMap().entries.map((entry) {
                  final index = entry.key;
                  final item = entry.value;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: cardBorder),
                    ),
                    child: Row(
                      children: [
                        // Quantity & Remove (Left Side in LTR, Right Side in RTL)
                        Column(
                          children: [
                            InkWell(
                              onTap: () {
                                ref
                                    .read(cartNotifierProvider.notifier)
                                    .removeItem(index);
                              },
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF261D2E)
                                      : const Color(0xFFF2EDF5),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.delete_outline,
                                  size: 16,
                                  color: AppColors.error,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF1D1724)
                                    : const Color(0xFFF9F7FA),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: cardBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  InkWell(
                                    onTap: () {
                                      ref
                                          .read(cartNotifierProvider.notifier)
                                          .updateQuantity(index, 1);
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Icon(Icons.add,
                                          size: 14,
                                          color: AppColors.accentGold),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4),
                                    child: Text(
                                      '${item.quantity > 0 ? item.quantity : 1}',
                                      style: GoogleFonts.cairo(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () {
                                      ref
                                          .read(cartNotifierProvider.notifier)
                                          .updateQuantity(index, -1);
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Icon(Icons.remove,
                                          size: 14,
                                          color: AppColors.accentGold),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(width: 12),

                        // Title & Info
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.cairo(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              if (item.description.isNotEmpty)
                                Text(
                                  item.description,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.cairo(
                                    fontSize: 11,
                                    color: textMuted,
                                  ),
                                ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  CurrencyText(
                                    '${(item.priceNumeric * (item.quantity > 0 ? item.quantity : 1)).toStringAsFixed(2)} ${isAr ? "ر.س" : "SAR"}',
                                    style: GoogleFonts.cairo(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.accentGold,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: item.isShopProduct
                                          ? AppColors.primaryMauve
                                              .withValues(alpha: 0.12)
                                          : AppColors.accentGold
                                              .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      item.isShopProduct
                                          ? (isAr
                                              ? 'منتج متجر'
                                              : 'Store Product')
                                          : (isAr ? 'حجز / تجربة' : 'Booking'),
                                      style: GoogleFonts.cairo(
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color: item.isShopProduct
                                            ? AppColors.primaryMauve
                                            : AppColors.accentGold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(width: 10),

                        // Image
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: CachedNetworkImage(
                            imageUrl: item.imageUrl,
                            width: 76,
                            height: 76,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              width: 76,
                              height: 76,
                              color: cardBg,
                              child: const Center(
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.accentGold),
                                ),
                              ),
                            ),
                            errorWidget: (_, __, ___) => Container(
                              width: 76,
                              height: 76,
                              color: cardBg,
                              child: Icon(
                                item.isShopProduct
                                    ? Icons.inventory_2_outlined
                                    : Icons.confirmation_number_outlined,
                                color: textMuted,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                const SizedBox(height: 12),

                // Coupon Box
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: cardBorder),
                  ),
                  child: Row(
                    children: [
                      // Apply Button
                      ElevatedButton(
                        onPressed: () async {
                          final code = _couponController.text.trim();
                          if (code.isNotEmpty) {
                            final errorMsg = await ref
                                .read(cartNotifierProvider.notifier)
                                .applyCoupon(code);
                            if (!context.mounted) return;
                            if (errorMsg == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isAr
                                        ? 'تم تطبيق كود الخصم بنجاح!'
                                        : 'Coupon applied successfully!',
                                    style: GoogleFonts.cairo(
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                  backgroundColor: AppColors.primaryMauve,
                                ),
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    errorMsg,
                                    style: GoogleFonts.cairo(
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                            }
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isDark
                              ? const Color(0xFF382944)
                              : const Color(0xFFEADFF2),
                          foregroundColor:
                              isDark ? Colors.white : const Color(0xFF533C5E),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isAr ? 'تطبيق' : 'Apply',
                            style: GoogleFonts.cairo(
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF533C5E),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              height: 1.25,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Text Field
                      Expanded(
                        child: TextField(
                          controller: _couponController,
                          textAlign: isAr ? TextAlign.right : TextAlign.left,
                          style: GoogleFonts.cairo(
                            color: textPrimary,
                            fontSize: 13,
                          ),
                          decoration: InputDecoration(
                            hintText: isAr
                                ? 'لديك كود خصم؟'
                                : 'Have a discount coupon?',
                            hintStyle: GoogleFonts.cairo(
                              color: textMuted,
                              fontSize: 13,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Customer & Delivery Info Card
                _buildDeliveryAndCustomerCard(
                  isAr: isAr,
                  isDark: isDark,
                  cardBg: cardBg,
                  cardBorder: cardBorder,
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                  hasShopProduct: cartState.hasShopProduct,
                ),

                const SizedBox(height: 16),

                // Order Summary Card ("ملخص الطلب")
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr ? 'ملخص الطلب' : 'Order Summary',
                        style: GoogleFonts.cairo(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Subtotal
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isAr ? 'المجموع الفرعي' : 'Subtotal',
                            style: GoogleFonts.cairo(
                              fontSize: 13,
                              color: textMuted,
                            ),
                          ),
                          CurrencyText(
                            '${cartState.subtotal.toStringAsFixed(2)} ${isAr ? "ر.س" : "SAR"}',
                            style: GoogleFonts.cairo(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                        ],
                      ),
                      if (cartState.discount > 0) ...[
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isAr ? 'خصم الكوبون' : 'Coupon Discount',
                              style: GoogleFonts.cairo(
                                fontSize: 13,
                                color: AppColors.success,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            CurrencyText(
                              '-${cartState.discount.toStringAsFixed(2)} ${isAr ? "ر.س" : "SAR"}',
                              style: GoogleFonts.cairo(
                                fontSize: 14,
                                color: AppColors.success,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      // Delivery / Shipping
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isAr ? 'التوصيل' : 'Delivery',
                            style: GoogleFonts.cairo(
                              fontSize: 13,
                              color: textMuted,
                            ),
                          ),
                          Text(
                            cartState.hasShopProduct
                                ? (isAr
                                    ? 'مجاني / يُحدد عند الشحن'
                                    : 'Free / At shipping')
                                : (isAr
                                    ? 'غير مطلوب (حجز إلكتروني)'
                                    : 'Not needed (Digital)'),
                            style: GoogleFonts.cairo(
                              fontSize: 12,
                              color: cartState.hasShopProduct
                                  ? textMuted
                                  : AppColors.accentGold,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Divider(color: cardBorder, height: 1),
                      ),
                      // Final Total
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isAr ? 'الإجمالي' : 'Total',
                            style: GoogleFonts.cairo(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          CurrencyText(
                            '${cartState.total.toStringAsFixed(2)} ${isAr ? "ر.س" : "SAR"}',
                            style: GoogleFonts.cairo(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.accentGold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Bottom Bar matching Figma
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              border: Border(top: BorderSide(color: cardBorder)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Builder(
                builder: (context) {
                  final authState = ref.watch(authProvider);
                  final isAuthenticated = authState.isAuthenticated;

                  return Row(
                    children: [
                      // Action Button
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _isProcessing
                              ? null
                              : (!isAuthenticated
                                  ? () => context.push('/login')
                                  : _handleCheckout),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryMauve,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                          ),
                          child: _isProcessing
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    !isAuthenticated
                                        ? (isAr
                                            ? 'تسجيل الدخول لإتمام الطلب'
                                            : 'Sign in to complete order')
                                        : (isAr
                                            ? 'إتمام الطلب'
                                            : 'Complete Order'),
                                    style: GoogleFonts.cairo(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      height: 1.25,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 24),
                      // Total Price Column
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isAr ? 'الإجمالي' : 'Total',
                            style: GoogleFonts.cairo(
                              fontSize: 11,
                              color: textMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          CurrencyText(
                            '${cartState.total.toStringAsFixed(2)} ${isAr ? "ر.س" : "SAR"}',
                            style: GoogleFonts.cairo(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: AppColors.accentGold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
