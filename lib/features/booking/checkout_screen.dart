import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/locale_provider.dart';
import '../../core/widgets/saudi_riyal_symbol.dart';
import '../auth/auth_provider.dart';
import '../experiences/experience_details_screen.dart';
import 'data/booking_draft.dart';
import 'data/booking_repository.dart';
import 'data/payment_gateways_provider.dart';
import '../cart/data/cart_repository.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  final String experienceId;
  final BookingDraft? draft;

  const CheckoutScreen({
    super.key,
    required this.experienceId,
    this.draft,
  });

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  int _adultsCount = 1;
  int _childrenCount = 0;
  late DateTime _selectedDate;
  String _selectedPaymentMethod = 'edfapay';
  bool _isSubmitting = false;
  String? _errorMessage;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _couponController = TextEditingController();

  double _discountAmount = 0.0;
  String? _appliedCoupon;

  @override
  void initState() {
    super.initState();
    _selectedDate =
        widget.draft?.date ?? DateTime.now().add(const Duration(days: 1));

    if (widget.draft != null && widget.draft!.personItems.isNotEmpty) {
      final items = widget.draft!.personItems;
      final childItem = items.firstWhere(
        (p) => p.name.contains('طفل') || p.name.toLowerCase().contains('child'),
        orElse: () => const BookingPersonItem(name: '', price: 0, quantity: 0),
      );
      final adultItem = items.firstWhere(
        (p) =>
            !p.name.contains('طفل') && !p.name.toLowerCase().contains('child'),
        orElse: () => items.first,
      );

      _adultsCount = adultItem.quantity > 0
          ? adultItem.quantity
          : (widget.draft!.totalGuests > 0 ? widget.draft!.totalGuests : 1);
      _childrenCount = childItem.quantity;
    } else if (widget.draft != null && widget.draft!.totalGuests > 0) {
      _adultsCount = widget.draft!.totalGuests;
      _childrenCount = 0;
    } else {
      _adultsCount = 1;
      _childrenCount = 0;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = ref.read(authProvider);
      if (auth.userName != null && auth.userName!.isNotEmpty) {
        _nameController.text = auth.userName!;
      }
      if (auth.userEmail != null && auth.userEmail!.isNotEmpty) {
        _emailController.text = auth.userEmail!;
      }
      if (auth.user?.phone != null && auth.user!.phone!.isNotEmpty) {
        _phoneController.text = auth.user!.phone!;
      } else {
        _phoneController.text = '0555123456';
      }
    });
  }

  double _getAdultPrice(BookingDraft? draft, [double fallback = 100.0]) {
    if (draft != null) {
      if (draft.personItems.isNotEmpty) {
        final adultItem = draft.personItems.firstWhere(
          (p) =>
              !p.name.contains('طفل') &&
              !p.name.toLowerCase().contains('child'),
          orElse: () => draft.personItems.first,
        );
        if (adultItem.price > 0) return adultItem.price;
      }
      if (draft.unitPrice > 0) return draft.unitPrice;
      if (draft.totalAmount > 0) {
        final count = draft.totalGuests > 0 ? draft.totalGuests : 1;
        return (draft.totalAmount / count).roundToDouble();
      }
    }
    return fallback;
  }

  double _getChildPrice(BookingDraft? draft, double adultPrice) {
    if (draft != null && draft.personItems.isNotEmpty) {
      final childItem = draft.personItems.firstWhere(
        (p) => p.name.contains('طفل') || p.name.toLowerCase().contains('child'),
        orElse: () => const BookingPersonItem(name: '', price: -1, quantity: 0),
      );
      if (childItem.price >= 0) return childItem.price;
    }
    return (adultPrice * 0.5).roundToDouble();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _notesController.dispose();
    _couponController.dispose();
    super.dispose();
  }

  void _applyCoupon(bool isAr) {
    final code = _couponController.text.trim().toUpperCase();
    if (code == 'MODEEFE' ||
        code == 'KSA2030' ||
        code == 'GOLD' ||
        code == 'MOFEEF') {
      setState(() {
        _discountAmount = 50.0;
        _appliedCoupon = code;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAr
                      ? 'تم تطبيق خصم بقيمة ٥٠ ﷼ بنجاح! 🎉'
                      : 'Coupon applied successfully (-50 ﷼)! 🎉',
                  style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } else if (code.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'رمز الكوبون غير صالح أو منتهي الصلاحية'
                : 'Invalid or expired coupon code',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  void _removeCoupon(bool isAr) {
    setState(() {
      _discountAmount = 0.0;
      _appliedCoupon = null;
      _couponController.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isAr ? 'تم إلغاء الكوبون' : 'Coupon removed',
          style: GoogleFonts.cairo(),
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _handleAddToCart({
    required int serviceId,
    required String serviceType,
    required String title,
    required int guests,
    required List<BookingPersonItem> personItems,
    required List<BookingExtraItem> extraItems,
    required double finalTotal,
    required bool isAr,
    required bool isDark,
    String? imageUrl,
    String? location,
  }) async {
    final auth = ref.read(authProvider);
    final name = _nameController.text.trim().isNotEmpty
        ? _nameController.text.trim()
        : (auth.userName?.trim().isNotEmpty == true
            ? auth.userName!.trim()
            : 'ضيف');
    final phone = _phoneController.text.trim().isNotEmpty
        ? _phoneController.text.trim()
        : (auth.user?.phone?.trim().isNotEmpty == true
            ? auth.user!.phone!.trim()
            : '0555123456');
    final email = _emailController.text.trim().isNotEmpty
        ? _emailController.text.trim()
        : (auth.userEmail?.trim().isNotEmpty == true
            ? auth.userEmail!.trim()
            : 'guest@mofeef.com');

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      final dateStr =
          '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

      final normalizedServiceType = serviceType.toLowerCase().trim();
      final isMuseumOrEvent = normalizedServiceType.contains('museum') ||
          normalizedServiceType.contains('event');
      final isCar = normalizedServiceType.contains('car');

      // Calculate proper end_date for car rentals
      final daysCount =
          (personItems.isNotEmpty && personItems.first.quantity > 0)
              ? personItems.first.quantity
              : (guests > 0 ? guests : 1);
      final endDate = widget.draft?.endDate ??
          (isCar
              ? _selectedDate
                  .add(Duration(days: daysCount > 1 ? daysCount - 1 : 0))
              : _selectedDate);
      final endDateStr =
          '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';

      // 1. Build ticket_types / person_types mappings matching Postman collection specifications
      final tiersMap = <String, Map<String, dynamic>>{};
      if (personItems.isNotEmpty) {
        for (int i = 0; i < personItems.length; i++) {
          if (personItems[i].quantity > 0) {
            tiersMap['$i'] = {'number': personItems[i].quantity};
          }
        }
      } else if (guests > 0) {
        tiersMap['0'] = {'number': guests};
      }

      final extraPriceMap = <String, Map<String, dynamic>>{};
      if (extraItems.isNotEmpty) {
        for (final item in extraItems) {
          if (item.index < 900) {
            extraPriceMap['${item.index}'] = {'enable': 1};
          }
        }
      }

      final extraData = <String, dynamic>{
        if (isMuseumOrEvent) ...{
          // Museums and Events strictly require 'ticket_types'
          'ticket_types': tiersMap,
        } else if (isCar) ...{
          'number': guests > 0 ? guests : 1,
          'end_date': endDateStr,
        } else ...{
          // Tours use person_types
          if (tiersMap.isNotEmpty && personItems.isNotEmpty)
            'person_types': tiersMap,
        },
        if (extraPriceMap.isNotEmpty) 'extra_price': extraPriceMap,
        'name': name,
        'email': email,
        'phone': phone,
        if (_notesController.text.trim().isNotEmpty)
          'notes': _notesController.text.trim(),
      };

      // 2. Call backend endpoint POST /booking/addToCart
      final response = await ref.read(bookingRepositoryProvider).addToCart(
            serviceId: serviceId,
            serviceType: serviceType,
            startDate: dateStr,
            guests: isMuseumOrEvent ? null : guests,
            extraData: extraData,
          );

      final bookingCode = response['booking_code']?.toString() ??
          'BK-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

      final newBooking = BookingItemModel(
        id: DateTime.now().millisecondsSinceEpoch % 1000000,
        code: bookingCode,
        serviceTitle: title,
        serviceType: serviceType,
        startDate: dateStr,
        total: finalTotal,
        status: 'draft',
        totalGuests: guests,
        image: imageUrl,
        location: location,
      );

      // 3. Save locally as draft booking
      await ref.read(bookingRepositoryProvider).saveBookingLocally(newBooking);

      // 4. Update local CartNotifier and fetch live cart from server
      ref.read(cartNotifierProvider.notifier).addBookingItem(
            id: newBooking.id.toString(),
            title: title,
            total: finalTotal,
            serviceType: serviceType,
            imageUrl: imageUrl,
          );
      try {
        await ref.read(cartNotifierProvider.notifier).fetchCart();
      } catch (_) {}

      // Invalidate history so it's fresh
      ref.invalidate(bookingHistoryProvider(''));
      ref.invalidate(bookingHistoryProvider('upcoming'));

      // 5. Show clean, modern success dialog
      if (mounted) {
        _showAddToCartSuccessDialog(
          context: context,
          booking: newBooking,
          bookingCode: bookingCode,
          dateStr: dateStr,
          guests: guests,
          finalTotal: finalTotal,
          isAr: isAr,
          isDark: isDark,
        );
      }
    } catch (e) {
      final cleanError = e
          .toString()
          .replaceAll('Exception: ', '')
          .replaceAll('ServerFailure: ', '')
          .trim();

      if (mounted) {
        setState(() {
          _errorMessage = cleanError;
        });

        // 1. Show interactive error alert dialog so user NEVER misses it
        _showErrorDialog(context, cleanError, isAr, isDark);

        // 2. Also show floating snackbar
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline_rounded,
                    color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    cleanError,
                    style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showErrorDialog(
      BuildContext context, String message, bool isAr, bool isDark) {
    showDialog(
      context: context,
      builder: (ctx) {
        final cardBg = isDark ? AppColors.darkCard : Colors.white;
        final textPrimary =
            isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
        final textMuted =
            isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

        return AlertDialog(
          backgroundColor: cardBg,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.error,
                  size: 32,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isAr ? 'تعذر إتمام الحجز' : 'Booking Alert',
                style: GoogleFonts.cairo(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: GoogleFonts.cairo(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: textMuted,
                  height: 1.4,
                ),
              ),
            ],
          ),
          actionsPadding:
              const EdgeInsets.only(left: 20, right: 20, bottom: 20),
          actions: [
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryMauve,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  isAr ? 'حسناً، فهمت' : 'OK, Got it',
                  style: GoogleFonts.cairo(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showAddToCartSuccessDialog({
    required BuildContext context,
    required BookingItemModel booking,
    required String bookingCode,
    required String dateStr,
    required int guests,
    required double finalTotal,
    required bool isAr,
    required bool isDark,
  }) {
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: cardBorder, width: 1.2),
        ),
        contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Glowing Cart Icon Header
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primaryMauve.withValues(alpha: 0.15),
                  border: Border.all(
                    color: AppColors.primaryMauve.withValues(alpha: 0.4),
                    width: 2,
                  ),
                ),
                child: const Icon(
                  Icons.add_shopping_cart_rounded,
                  color: AppColors.primaryMauve,
                  size: 40,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isAr ? 'تمت الإضافة إلى السلة! 🛒' : 'Added to Cart! 🛒',
                style: GoogleFonts.cairo(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                isAr
                    ? 'تم حفظ الخدمة بنجاح في سلتك على السيرفر. يمكنك استكمال الدفع الآن أو الاستمرار في استكشاف المزيد.'
                    : 'The service was added to your cart. You can complete checkout now or continue exploring.',
                style: GoogleFonts.cairo(fontSize: 13, color: textSub),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),

              // Booking Reference Card
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF140F1B)
                      : const Color(0xFFF7F4F9),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr ? 'رقم الحجز المرجعي' : 'Booking Reference',
                          style:
                              GoogleFonts.cairo(fontSize: 11, color: textSub),
                        ),
                        Text(
                          bookingCode,
                          style: GoogleFonts.cairo(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.accentGold,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy_rounded,
                          size: 20, color: AppColors.primaryMauve),
                      tooltip: isAr ? 'نسخ رقم الحجز' : 'Copy code',
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: bookingCode));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isAr ? 'تم نسخ رقم الحجز' : 'Booking code copied',
                              style: GoogleFonts.cairo(),
                            ),
                            duration: const Duration(seconds: 2),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Item Details Breakdown
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF140F1B)
                      : const Color(0xFFF7F4F9),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: cardBorder),
                ),
                child: Column(
                  children: [
                    _buildReceiptRow(
                      label: isAr ? 'الخدمة:' : 'Service:',
                      value: booking.serviceTitle,
                      isDark: isDark,
                      isBold: true,
                    ),
                    const SizedBox(height: 8),
                    _buildReceiptRow(
                      label: isAr ? 'الموعد:' : 'Date:',
                      value: dateStr,
                      isDark: isDark,
                    ),
                    const SizedBox(height: 8),
                    _buildReceiptRow(
                      label: isAr ? 'الضيوف / التذاكر:' : 'Guests:',
                      value: '$guests ${isAr ? 'تذاكر' : 'tickets'}',
                      isDark: isDark,
                    ),
                    const SizedBox(height: 8),
                    Divider(color: cardBorder, height: 1),
                    const SizedBox(height: 8),
                    _buildReceiptRow(
                      label: isAr ? 'الإجمالي:' : 'Total:',
                      value: '${finalTotal.toStringAsFixed(2)} ﷼',
                      isDark: isDark,
                      isGold: true,
                      isBold: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Primary Action: View Cart & Checkout
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryMauve,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.shopping_cart_checkout_rounded,
                      size: 20),
                  label: Text(
                    isAr ? 'عرض السلة وإتمام الدفع' : 'View Cart & Checkout',
                    style: GoogleFonts.cairo(
                      fontWeight: FontWeight.bold,
                      fontSize: 14.5,
                    ),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    context.push('/cart');
                  },
                ),
              ),
              const SizedBox(height: 8),

              // Secondary Action: Continue Browsing
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.pop();
                },
                child: Text(
                  isAr ? 'متابعة استكشاف الخدمات' : 'Continue Browsing',
                  style: GoogleFonts.cairo(
                    color: textSub,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReceiptRow({
    required String label,
    required String value,
    required bool isDark,
    bool isBold = false,
    bool isGold = false,
  }) {
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        CurrencyText(
          label,
          style: GoogleFonts.cairo(
            fontSize: 12,
            color: textSub,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: CurrencyText(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.cairo(
              fontSize: 13,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: isGold ? AppColors.accentGold : textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAuthenticated = ref.watch(authProvider).isAuthenticated;
    final currentLocale = ref.watch(localeProvider);
    final isAr = currentLocale.languageCode == 'ar';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final textMuted =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final surfaceBg =
        isDark ? const Color(0xFF161220) : const Color(0xFFFAF7FC);

    final visibleGateways = ref.watch(visiblePaymentGatewaysProvider);
    final gatewaysAsync = ref.watch(paymentGatewaysProvider);

    // If draft is passed from any service sheet (car, tour, museum, event), use it directly!
    if (widget.draft != null) {
      final draft = widget.draft!;
      final adultPrice = _getAdultPrice(draft);
      final childPrice = _getChildPrice(draft, adultPrice);
      final extraTotal = draft.extraItems.fold(0.0, (sum, e) => sum + e.price);
      final subtotal = (_adultsCount * adultPrice) +
          (_childrenCount * childPrice) +
          extraTotal;
      final finalTotal =
          (subtotal - _discountAmount).clamp(0.0, double.infinity);

      return _buildCheckoutScaffold(
        context: context,
        isAr: isAr,
        isDark: isDark,
        bg: bg,
        cardBg: cardBg,
        cardBorder: cardBorder,
        textPrimary: textPrimary,
        textSub: textSub,
        textMuted: textMuted,
        surfaceBg: surfaceBg,
        title: draft.title,
        serviceType: draft.serviceType,
        serviceId: draft.serviceId,
        imageUrl: draft.imageUrl,
        location: draft.location,
        adultPrice: adultPrice,
        childPrice: childPrice,
        extraItems: draft.extraItems,
        subtotal: subtotal,
        finalTotal: finalTotal,
        visibleGateways: visibleGateways,
        gatewaysAsync: gatewaysAsync,
      );
    }

    // Fallback: Fetch from tourDetailProvider if no draft was passed
    final tourAsync = ref.watch(tourDetailProvider(widget.experienceId));

    return tourAsync.when(
      data: (tour) {
        final adultPrice = tour.salePrice ?? tour.price;
        final childPrice = (adultPrice * 0.5).roundToDouble();
        final subtotal =
            (_adultsCount * adultPrice) + (_childrenCount * childPrice);
        final finalTotal =
            (subtotal - _discountAmount).clamp(0.0, double.infinity);

        return _buildCheckoutScaffold(
          context: context,
          isAr: isAr,
          isDark: isDark,
          bg: bg,
          cardBg: cardBg,
          cardBorder: cardBorder,
          textPrimary: textPrimary,
          textSub: textSub,
          textMuted: textMuted,
          surfaceBg: surfaceBg,
          title: tour.title,
          serviceType: 'tour',
          serviceId: int.tryParse(widget.experienceId) ?? 1,
          imageUrl: tour.imageUrl,
          location: tour.locationName ?? tour.address,
          adultPrice: adultPrice,
          childPrice: childPrice,
          extraItems: const [],
          subtotal: subtotal,
          finalTotal: finalTotal,
          visibleGateways: visibleGateways,
          gatewaysAsync: gatewaysAsync,
        );
      },
      loading: () => Scaffold(
        backgroundColor: bg,
        appBar: _buildAppBar(
            context, isAr, isDark, textPrimary, cardBorder, cardBg),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(color: AppColors.accentGold),
              const SizedBox(height: 16),
              Text(
                isAr
                    ? 'جاري تجهيز تفاصيل الحجز...'
                    : 'Preparing booking details...',
                style: GoogleFonts.cairo(color: textSub),
              ),
            ],
          ),
        ),
      ),
      error: (_, __) => Scaffold(
        backgroundColor: bg,
        appBar: _buildAppBar(
            context, isAr, isDark, textPrimary, cardBorder, cardBg),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline_rounded,
                    size: 64, color: AppColors.error),
                const SizedBox(height: 16),
                Text(
                  isAr
                      ? 'تعذر تحميل بيانات التجربة للحجز'
                      : 'Failed to load booking details',
                  style: GoogleFonts.cairo(
                    color: textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryMauve,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => context.pop(),
                  child: Text(
                    isAr ? 'الرجوع' : 'Go Back',
                    style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    bool isAr,
    bool isDark,
    Color textPrimary,
    Color cardBorder,
    Color cardBg,
  ) {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      title: Text(
        isAr ? 'حجز الخدمة' : 'Book Service',
        style: GoogleFonts.cairo(
          fontWeight: FontWeight.bold,
          fontSize: 16,
          color: textPrimary,
        ),
      ),
      leading: Padding(
        padding: const EdgeInsets.all(8.0),
        child: GestureDetector(
          onTap: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
          child: Container(
            decoration: BoxDecoration(
              color: cardBg,
              shape: BoxShape.circle,
              border: Border.all(color: cardBorder),
            ),
            child: Icon(
              isAr
                  ? Icons.arrow_back_ios_new_rounded
                  : Icons.arrow_forward_ios_rounded,
              size: 16,
              color: textPrimary,
            ),
          ),
        ),
      ),
      actions: [
        Container(
          margin: const EdgeInsetsDirectional.only(end: 14),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.accentGold.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border:
                Border.all(color: AppColors.accentGold.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_rounded,
                  size: 14, color: AppColors.accentGold),
              const SizedBox(width: 4),
              Text(
                isAr ? 'دفع آمن' : 'Secure',
                style: GoogleFonts.cairo(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.accentGold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCheckoutScaffold({
    required BuildContext context,
    required bool isAr,
    required bool isDark,
    required Color bg,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSub,
    required Color textMuted,
    required Color surfaceBg,
    required String title,
    required String serviceType,
    required int serviceId,
    required String? imageUrl,
    required String? location,
    required double adultPrice,
    required double childPrice,
    required List<BookingExtraItem> extraItems,
    required double subtotal,
    required double finalTotal,
    required List<PaymentGatewayItem> visibleGateways,
    required AsyncValue<List<PaymentGatewayItem>> gatewaysAsync,
  }) {
    return Scaffold(
      backgroundColor: bg,
      appBar:
          _buildAppBar(context, isAr, isDark, textPrimary, cardBorder, cardBg),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 0. Stepper Indicator
            _buildStepperHeader(
                isAr, isDark, cardBg, cardBorder, textPrimary, textSub),
            const SizedBox(height: 16),

            // 1. Service Summary Card
            _buildServiceSummaryCard(
              isAr: isAr,
              isDark: isDark,
              cardBg: cardBg,
              cardBorder: cardBorder,
              textPrimary: textPrimary,
              textSub: textSub,
              title: title,
              serviceType: serviceType,
              imageUrl: imageUrl,
              location: location,
            ),
            const SizedBox(height: 16),

            // 2. Selected Visit Date Card
            _buildDateSelectionCard(
              isAr: isAr,
              isDark: isDark,
              cardBg: cardBg,
              cardBorder: cardBorder,
              textPrimary: textPrimary,
              textSub: textSub,
            ),
            const SizedBox(height: 16),

            // 3. Tickets / Guests Breakdown Card (البالغين والأطفال)
            _buildTicketsBreakdownCard(
              isAr: isAr,
              isDark: isDark,
              cardBg: cardBg,
              cardBorder: cardBorder,
              textPrimary: textPrimary,
              textSub: textSub,
              adultPrice: adultPrice,
              childPrice: childPrice,
              extraItems: extraItems,
            ),
            const SizedBox(height: 16),

            // // 4. Coupon Section
            // _buildCouponCard(
            //   isAr: isAr,
            //   isDark: isDark,
            //   cardBg: cardBg,
            //   cardBorder: cardBorder,
            //   surfaceBg: surfaceBg,
            //   textPrimary: textPrimary,
            //   textSub: textSub,
            // ),
            // const SizedBox(height: 16),

            // 5. Payment Gateways Section
            _buildPaymentGatewaysSection(
              isAr: isAr,
              isDark: isDark,
              cardBg: cardBg,
              cardBorder: cardBorder,
              textPrimary: textPrimary,
              textSub: textSub,
              visibleGateways: visibleGateways,
              gatewaysAsync: gatewaysAsync,
            ),
            const SizedBox(height: 16),

            // 6. Total Receipt Breakdown Card
            _buildReceiptSummaryCard(
              isAr: isAr,
              isDark: isDark,
              cardBg: cardBg,
              cardBorder: cardBorder,
              textPrimary: textPrimary,
              textSub: textSub,
              adultPrice: adultPrice,
              childPrice: childPrice,
              extraItems: extraItems,
              subtotal: subtotal,
              finalTotal: finalTotal,
            ),
            const SizedBox(height: 16),

            // 7. Trust Badges
            _buildTrustBadges(isAr, isDark, cardBg, cardBorder, textSub),
            const SizedBox(height: 24),
          ],
        ),
      ),
      bottomNavigationBar: _buildStickyBottomBar(
        context: context,
        isAr: isAr,
        isDark: isDark,
        cardBg: cardBg,
        cardBorder: cardBorder,
        textPrimary: textPrimary,
        textSub: textSub,
        finalTotal: finalTotal,
        serviceId: serviceId,
        serviceType: serviceType,
        title: title,
        adultPrice: adultPrice,
        childPrice: childPrice,
        extraItems: extraItems,
        imageUrl: imageUrl,
        location: location,
      ),
    );
  }

  // --- Step Indicator ---
  Widget _buildStepperHeader(
    bool isAr,
    bool isDark,
    Color cardBg,
    Color cardBorder,
    Color textPrimary,
    Color textSub,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        children: [
          // Step 1: Selected
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check, size: 16, color: AppColors.success),
          ),
          const SizedBox(width: 8),
          Text(
            isAr ? 'الخدمة' : 'Service',
            style: GoogleFonts.cairo(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: textSub,
            ),
          ),
          const SizedBox(width: 8),

          // Connector line
          Expanded(
            child: Container(
              height: 2,
              decoration: BoxDecoration(
                color: AppColors.primaryMauve,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Step 2: Payment & Confirm (Active)
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primaryMauve, AppColors.primaryMauveDark],
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryMauve.withValues(alpha: 0.4),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: Text(
                '2',
                style: GoogleFonts.cairo(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            isAr ? 'الإضافة للسلة' : 'Add to Cart',
            style: GoogleFonts.cairo(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppColors.accentGold,
            ),
          ),
        ],
      ),
    );
  }

  // --- 1. Service Summary Card ---
  Widget _buildServiceSummaryCard({
    required bool isAr,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSub,
    required String title,
    required String serviceType,
    required String? imageUrl,
    required String? location,
  }) {
    String typeLabel;
    IconData typeIcon;
    switch (serviceType) {
      case 'car':
        typeLabel = isAr ? 'تأجير سيارة' : 'Car Rental';
        typeIcon = Icons.directions_car_outlined;
        break;
      case 'event':
        typeLabel = isAr ? 'فعالية ترفيهية' : 'Event';
        typeIcon = Icons.confirmation_number_outlined;
        break;
      case 'museum':
        typeLabel = isAr ? 'معلم ومتحف' : 'Museum';
        typeIcon = Icons.museum_outlined;
        break;
      case 'guide':
        typeLabel = isAr ? 'مرشد سياحي' : 'Tour Guide';
        typeIcon = Icons.person_pin_circle_outlined;
        break;
      default:
        typeLabel = isAr ? 'مسار وتجربة سياحية' : 'Tour & Experience';
        typeIcon = Icons.explore_outlined;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: CachedNetworkImage(
              imageUrl: imageUrl ??
                  'https://images.unsplash.com/photo-1590073844006-33379778ae09?w=800&q=80',
              width: 84,
              height: 84,
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(
                width: 84,
                height: 84,
                color:
                    isDark ? const Color(0xFF282035) : const Color(0xFFE9E2EE),
                child: const Center(
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: AppColors.accentGold),
                ),
              ),
              errorWidget: (context, url, error) => Container(
                width: 84,
                height: 84,
                color:
                    isDark ? const Color(0xFF282035) : const Color(0xFFE9E2EE),
                child: const Icon(Icons.image_not_supported_outlined,
                    color: Colors.grey),
              ),
            ),
          ),
          const SizedBox(width: 14),

          // Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Service Type Pill
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primaryMauve.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: AppColors.primaryMauve.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(typeIcon, size: 12, color: AppColors.primaryMauve),
                      const SizedBox(width: 4),
                      Text(
                        typeLabel,
                        style: GoogleFonts.cairo(
                          color: AppColors.primaryMauve,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),

                // Title
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cairo(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 6),

                // Location Row
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined,
                        size: 14, color: AppColors.accentGold),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        location ??
                            (isAr
                                ? 'المملكة العربية السعودية'
                                : 'Saudi Arabia'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cairo(fontSize: 11, color: textSub),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- 2. Date Selection Card ---
  Widget _buildDateSelectionCard({
    required bool isAr,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSub,
  }) {
    final isCar = widget.draft?.serviceType == 'car';
    final hasEndDate = widget.draft?.endDate != null;
    final endDate = widget.draft?.endDate;

    final formattedDate = hasEndDate
        ? '${DateFormat('dd/MM/yyyy').format(_selectedDate)} ➔ ${DateFormat('dd/MM/yyyy').format(endDate!)}'
        : DateFormat('EEEE, d MMMM yyyy', isAr ? 'ar' : 'en')
            .format(_selectedDate);

    final titleLabel = isCar
        ? (isAr ? 'فترة استئجار السيارة' : 'Car Rental Period')
        : (isAr ? 'موعد الزيارة المحدد' : 'Selected Visit Date');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.calendar_month_rounded,
                      color: AppColors.accentGold, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    titleLabel,
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                ],
              ),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 90)),
                    builder: (context, child) {
                      return Theme(
                        data: Theme.of(context).copyWith(
                          colorScheme: isDark
                              ? const ColorScheme.dark(
                                  primary: AppColors.accentGold,
                                  surface: AppColors.darkCard,
                                  onSurface: AppColors.darkTextPrimary,
                                )
                              : const ColorScheme.light(
                                  primary: AppColors.primaryMauve,
                                  surface: AppColors.lightCard,
                                  onSurface: AppColors.lightTextPrimary,
                                ),
                        ),
                        child: child!,
                      );
                    },
                  );
                  if (picked != null) {
                    setState(() => _selectedDate = picked);
                  }
                },
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(
                    isAr ? 'تغيير الموعد' : 'Change Date',
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryMauve,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF140F1B) : const Color(0xFFF7F4F9),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cardBorder),
            ),
            child: Row(
              children: [
                const Icon(Icons.event_available_rounded,
                    size: 18, color: AppColors.primaryMauve),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    formattedDate,
                    style: GoogleFonts.cairo(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- 3. Tickets Breakdown Card (البالغين والأطفال أو السيارات) ---
  Widget _buildTicketsBreakdownCard({
    required bool isAr,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSub,
    required double adultPrice,
    required double childPrice,
    required List<BookingExtraItem> extraItems,
  }) {
    final isCar = widget.draft?.serviceType == 'car';
    final totalTickets = _adultsCount + _childrenCount;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    isCar
                        ? Icons.directions_car_filled_rounded
                        : Icons.people_alt_rounded,
                    color: AppColors.accentGold,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isCar
                        ? (isAr ? 'تفاصيل سيارة الإيجار' : 'Car Rental Details')
                        : (isAr
                            ? 'عدد الضيوف والتذاكر'
                            : 'Guests & Tickets Count'),
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primaryMauve.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  isCar
                      ? '$_adultsCount ${isAr ? 'سيارة' : 'Cars'}'
                      : '$totalTickets ${isAr ? 'تذاكر' : 'Tickets'}',
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryMauve,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 1. Adults / Cars Counter Row
          _buildGuestCounterTile(
            title: isCar
                ? (isAr ? 'عدد السيارات' : 'Cars Count')
                : (isAr ? 'البالغين' : 'Adults'),
            subtitle: isCar
                ? (isAr ? 'حسب المواصفات المختارة' : 'Selected specifications')
                : (isAr ? 'من 17 سنة فما فوق' : 'Age 17 and above'),
            price: adultPrice,
            count: _adultsCount,
            minCount: 1,
            isAr: isAr,
            isDark: isDark,
            cardBg: cardBg,
            cardBorder: cardBorder,
            textPrimary: textPrimary,
            textSub: textSub,
            onDecrement:
                _adultsCount > 1 ? () => setState(() => _adultsCount--) : null,
            onIncrement: () => setState(() => _adultsCount++),
          ),

          // 2. Children Counter Row (Tours/Events only, hidden for cars)
          if (!isCar) ...[
            const SizedBox(height: 10),
            _buildGuestCounterTile(
              title: isAr ? 'الأطفال' : 'Children',
              subtitle: isAr ? 'أقل من 17 سنة' : 'Under 17 years',
              price: childPrice,
              count: _childrenCount,
              minCount: 0,
              isAr: isAr,
              isDark: isDark,
              cardBg: cardBg,
              cardBorder: cardBorder,
              textPrimary: textPrimary,
              textSub: textSub,
              onDecrement: _childrenCount > 0
                  ? () => setState(() => _childrenCount--)
                  : null,
              onIncrement: () => setState(() => _childrenCount++),
            ),
          ],

          // Extra items add-ons if any
          if (extraItems.isNotEmpty) ...[
            const SizedBox(height: 14),
            Divider(color: cardBorder, height: 1),
            const SizedBox(height: 10),
            Text(
              isAr ? 'الخدمات الإضافية المختارة:' : 'Selected Extras:',
              style: GoogleFonts.cairo(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: textSub,
              ),
            ),
            const SizedBox(height: 6),
            ...extraItems.map(
              (e) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '+ ${e.name}',
                      style: GoogleFonts.cairo(fontSize: 13, color: textSub),
                    ),
                    CurrencyText(
                      '+${e.price.toStringAsFixed(2)} ${isAr ? '﷼' : 'SAR'}',
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: textSub,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGuestCounterTile({
    required String title,
    required String subtitle,
    required double price,
    required int count,
    required int minCount,
    required bool isAr,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSub,
    required VoidCallback? onDecrement,
    required VoidCallback onIncrement,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF140F1B) : const Color(0xFFF7F4F9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cairo(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.accentGold.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: CurrencyText(
                        price > 0
                            ? '${price.toStringAsFixed(2)} ${isAr ? '﷼' : 'SAR'}'
                            : (isAr ? 'مجاناً' : 'Free'),
                        style: GoogleFonts.cairo(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.accentGold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cairo(
                    fontSize: 11,
                    color: textSub,
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: [
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(color: cardBorder),
                  ),
                  padding: const EdgeInsets.all(6),
                  minimumSize: const Size(34, 34),
                ),
                icon: Icon(
                  Icons.remove,
                  size: 16,
                  color: onDecrement != null
                      ? AppColors.primaryMauve
                      : textSub.withValues(alpha: 0.3),
                ),
                onPressed: onDecrement,
              ),
              Container(
                constraints: const BoxConstraints(minWidth: 32),
                alignment: Alignment.center,
                child: Text(
                  '$count',
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.accentGold,
                  ),
                ),
              ),
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(color: cardBorder),
                  ),
                  padding: const EdgeInsets.all(6),
                  minimumSize: const Size(34, 34),
                ),
                icon: const Icon(Icons.add,
                    size: 16, color: AppColors.primaryMauve),
                onPressed: onIncrement,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- 5. Coupon Card ---
  Widget _buildCouponCard({
    required bool isAr,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color surfaceBg,
    required Color textPrimary,
    required Color textSub,
  }) {
    final hasCoupon = _discountAmount > 0 && _appliedCoupon != null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color:
              hasCoupon ? AppColors.success.withValues(alpha: 0.5) : cardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.discount_outlined,
                  color: AppColors.accentGold, size: 20),
              const SizedBox(width: 8),
              Text(
                isAr ? 'كوبون الخصم' : 'Discount Coupon',
                style: GoogleFonts.cairo(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (hasCoupon) ...[
            // Applied Coupon State
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border:
                    Border.all(color: AppColors.success.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded,
                      color: AppColors.success, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${isAr ? 'تم تطبيق الكوبون:' : 'Applied Code:'} $_appliedCoupon',
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.success,
                          ),
                        ),
                        CurrencyText(
                          isAr
                              ? 'خصم ٥٠ ﷼ من المجموع النهائي'
                              : '50 SAR discount deducted from total',
                          style:
                              GoogleFonts.cairo(fontSize: 11, color: textSub),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded,
                        size: 18, color: AppColors.error),
                    tooltip: isAr ? 'إلغاء الكوبون' : 'Remove coupon',
                    onPressed: () => _removeCoupon(isAr),
                  ),
                ],
              ),
            ),
          ] else ...[
            // Input code row
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _couponController,
                    textCapitalization: TextCapitalization.characters,
                    style: GoogleFonts.cairo(fontSize: 13, color: textPrimary),
                    decoration: InputDecoration(
                      hintText: isAr
                          ? 'أدخل الرمز (مثال: MODEEFE)'
                          : 'Enter promo code (e.g. MODEEFE)',
                      hintStyle: GoogleFonts.cairo(
                          fontSize: 12, color: textSub.withValues(alpha: 0.6)),
                      prefixIcon: const Icon(Icons.local_offer_outlined,
                          color: AppColors.primaryMauve, size: 18),
                      filled: true,
                      fillColor: surfaceBg,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: cardBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                            color: AppColors.primaryMauve, width: 1.5),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryMauve,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => _applyCoupon(isAr),
                  child: Text(
                    isAr ? 'تطبيق' : 'Apply',
                    style: GoogleFonts.cairo(
                        fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ],
            ),
            // const SizedBox(height: 6),
            // Text(
            //   isAr ? '💡 جرب كود: MODEEFE أو KSA2030 لخصم ٥٠ ﷼' : '💡 Try promo code: MODEEFE or KSA2030 for 50 SAR discount',
            //   style: GoogleFonts.cairo(fontSize: 11, color: textSub),
            // ),
          ],
        ],
      ),
    );
  }

  // --- 6. Payment Gateways Section ---
  Widget _buildPaymentGatewaysSection({
    required bool isAr,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSub,
    required List<PaymentGatewayItem> visibleGateways,
    required AsyncValue<List<PaymentGatewayItem>> gatewaysAsync,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.payment_rounded,
                      color: AppColors.accentGold, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    isAr ? 'طريقة وبوابة الدفع' : 'Payment Method',
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isAr ? 'مشفر 100%' : '100% Encrypted',
                  style: GoogleFonts.cairo(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: AppColors.success,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isAr
                ? 'اختر بوابتك المفضلة لإتمام الحجز بأمان'
                : 'Select your preferred gateway to complete booking safely',
            style: GoogleFonts.cairo(fontSize: 11, color: textSub),
          ),
          const SizedBox(height: 14),
          gatewaysAsync.when(
            data: (gateways) {
              return Column(
                children: gateways
                    .map((gw) => _buildGatewayTile(gw, isAr, isDark, cardBg,
                        cardBorder, textPrimary, textSub))
                    .toList(),
              );
            },
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(color: AppColors.accentGold),
              ),
            ),
            error: (_, __) => Column(
              children: visibleGateways
                  .map((gw) => _buildGatewayTile(gw, isAr, isDark, cardBg,
                      cardBorder, textPrimary, textSub))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGatewayTile(
    PaymentGatewayItem gateway,
    bool isAr,
    bool isDark,
    Color cardBg,
    Color cardBorder,
    Color textPrimary,
    Color textSub,
  ) {
    final visibleGateways = ref.read(visiblePaymentGatewaysProvider);
    final effectiveSelection =
        visibleGateways.any((g) => g.id == _selectedPaymentMethod)
            ? _selectedPaymentMethod
            : (visibleGateways.isNotEmpty
                ? visibleGateways.first.id
                : _selectedPaymentMethod);
    final isSelected = effectiveSelection == gateway.id;

    IconData iconData = Icons.credit_card_rounded;
    if (gateway.iconType == 'apple_pay') {
      iconData = Icons.phone_iphone;
    } else if (gateway.iconType == 'wallet') {
      iconData = Icons.account_balance_wallet_outlined;
    } else if (gateway.iconType == 'offline') {
      iconData = Icons.handshake_outlined;
    }

    return GestureDetector(
      onTap: () => setState(() => _selectedPaymentMethod = gateway.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.accentGold.withValues(alpha: isDark ? 0.12 : 0.08)
              : (isDark ? const Color(0xFF140F1B) : const Color(0xFFF7F4F9)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.accentGold : cardBorder,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Radio Indicator
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? AppColors.accentGold : cardBorder,
                      width: 2,
                    ),
                    color:
                        isSelected ? AppColors.accentGold : Colors.transparent,
                  ),
                  child: isSelected
                      ? const Icon(Icons.check, size: 14, color: Colors.white)
                      : null,
                ),
                const SizedBox(width: 12),

                // Gateway Icon
                Icon(
                  iconData,
                  color: isSelected
                      ? AppColors.accentGold
                      : AppColors.primaryMauve,
                  size: 22,
                ),
                const SizedBox(width: 10),

                // Gateway Name
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr ? gateway.nameAr : gateway.name,
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.w600,
                          color: textPrimary,
                        ),
                      ),
                      Text(
                        isAr ? gateway.descAr : gateway.desc,
                        style: GoogleFonts.cairo(
                          fontSize: 11,
                          color: textSub,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Supported Card Logos Chips for EdfaPay or Moyasar
            if (gateway.isEdfaPay || gateway.isMoyasar) ...[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 32),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _buildPaymentBadge('مدى Mada', const Color(0xFF007E33)),
                    _buildPaymentBadge(
                        'Apple Pay', isDark ? Colors.white : Colors.black),
                    _buildPaymentBadge('Visa', const Color(0xFF1A1F71)),
                    _buildPaymentBadge('Mastercard', const Color(0xFFEB001B)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  // --- 6. Total Receipt Breakdown Card ---
  Widget _buildReceiptSummaryCard({
    required bool isAr,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSub,
    required double adultPrice,
    required double childPrice,
    required List<BookingExtraItem> extraItems,
    required double subtotal,
    required double finalTotal,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long_outlined,
                  color: AppColors.accentGold, size: 20),
              const SizedBox(width: 8),
              Text(
                isAr ? 'ملخص الفاتورة والمجموع' : 'Bill Breakdown & Summary',
                style: GoogleFonts.cairo(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Adults or Car rental breakdown
          _buildReceiptRow(
            label: (widget.draft?.serviceType == 'car')
                ? '${isAr ? 'إيجار السيارة' : 'Car Rental'} ($_adultsCount × ${adultPrice.toStringAsFixed(2)} ${isAr ? '﷼' : 'SAR'}):'
                : '${isAr ? 'البالغين' : 'Adults'} ($_adultsCount × ${adultPrice.toStringAsFixed(2)} ${isAr ? '﷼' : 'SAR'}):',
            value:
                '${(_adultsCount * adultPrice).toStringAsFixed(2)} ${isAr ? '﷼' : 'SAR'}',
            isDark: isDark,
          ),

          // Children breakdown (hidden for cars)
          if (widget.draft?.serviceType != 'car' && _childrenCount > 0) ...[
            const SizedBox(height: 8),
            _buildReceiptRow(
              label:
                  '${isAr ? 'الأطفال' : 'Children'} ($_childrenCount × ${childPrice.toStringAsFixed(2)} ${isAr ? '﷼' : 'SAR'}):',
              value:
                  '${(_childrenCount * childPrice).toStringAsFixed(2)} ${isAr ? '﷼' : 'SAR'}',
              isDark: isDark,
            ),
          ],

          // Extras
          if (extraItems.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...extraItems.map(
              (e) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: _buildReceiptRow(
                  label: '+ ${e.name}:',
                  value: '+${e.price.toStringAsFixed(2)} ${isAr ? '﷼' : 'SAR'}',
                  isDark: isDark,
                ),
              ),
            ),
          ],

          const SizedBox(height: 8),
          Divider(color: cardBorder, height: 1),
          const SizedBox(height: 8),

          _buildReceiptRow(
            label: isAr ? 'المجموع الفرعي:' : 'Subtotal:',
            value: '${subtotal.toStringAsFixed(2)} ${isAr ? '﷼' : 'SAR'}',
            isDark: isDark,
          ),
          if (_discountAmount > 0) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${isAr ? 'خصم الكوبون' : 'Coupon Discount'} ($_appliedCoupon):',
                  style:
                      GoogleFonts.cairo(fontSize: 12, color: AppColors.success),
                ),
                CurrencyText(
                  '-${_discountAmount.toStringAsFixed(2)} ${isAr ? '﷼' : 'SAR'}',
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.success,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          _buildReceiptRow(
            label: isAr ? 'ضريبة القيمة المضافة (١٥٪):' : 'VAT (15%):',
            value: isAr ? 'مشمولة في السعر' : 'Included in price',
            isDark: isDark,
          ),
          const SizedBox(height: 12),
          Divider(color: cardBorder, height: 1),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAr ? 'المجموع النهائي المطلوب' : 'Grand Total Due',
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                  Text(
                    isAr
                        ? 'شامل كافة الرسوم والضرائب'
                        : 'All taxes and fees included',
                    style: GoogleFonts.cairo(fontSize: 10, color: textSub),
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    finalTotal.toStringAsFixed(2),
                    style: GoogleFonts.cairo(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColors.accentGold,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const SaudiRiyalSymbol(
                    size: 18,
                    color: AppColors.accentGold,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- 8. Trust Badges ---
  Widget _buildTrustBadges(
    bool isAr,
    bool isDark,
    Color cardBg,
    Color cardBorder,
    Color textSub,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF140F1B) : const Color(0xFFF7F4F9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildTrustBadgeItem(
            icon: Icons.lock_outline_rounded,
            label: isAr ? 'دفع مشفر 256-bit' : '256-bit Secure',
            textSub: textSub,
          ),
          Container(width: 1, height: 20, color: cardBorder),
          _buildTrustBadgeItem(
            icon: Icons.bolt_rounded,
            label: isAr ? 'تأكيد فوري' : 'Instant Confirmation',
            textSub: textSub,
          ),
          Container(width: 1, height: 20, color: cardBorder),
          _buildTrustBadgeItem(
            icon: Icons.verified_user_outlined,
            label: isAr ? 'ضمان ضيف' : 'Modeefe Guarantee',
            textSub: textSub,
          ),
        ],
      ),
    );
  }

  Widget _buildTrustBadgeItem({
    required IconData icon,
    required String label,
    required Color textSub,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.accentGold),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.cairo(
              fontSize: 10, fontWeight: FontWeight.w600, color: textSub),
        ),
      ],
    );
  }

  // --- Sticky Bottom Action Bar ---
  Widget _buildStickyBottomBar({
    required BuildContext context,
    required bool isAr,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSub,
    required double finalTotal,
    required int serviceId,
    required String serviceType,
    required String title,
    required double adultPrice,
    required double childPrice,
    required List<BookingExtraItem> extraItems,
    String? imageUrl,
    String? location,
  }) {
    final isAuthenticated = ref.watch(authProvider).isAuthenticated;
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: BoxDecoration(
        color: cardBg,
        border: Border(top: BorderSide(color: cardBorder)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_errorMessage != null) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.4),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded,
                      color: AppColors.error, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: GoogleFonts.cairo(
                        color: AppColors.error,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _errorMessage = null),
                    child: const Icon(Icons.close_rounded,
                        color: AppColors.error, size: 16),
                  ),
                ],
              ),
            ),
          ],
          Row(
            children: [
              // Total Amount Info
              Expanded(
                flex: 2,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'الإجمالي المطلوب' : 'Total Due',
                      style: GoogleFonts.cairo(fontSize: 11, color: textSub),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          finalTotal.toStringAsFixed(2),
                          style: GoogleFonts.cairo(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppColors.accentGold,
                          ),
                        ),
                        const SizedBox(width: 5),
                        const SaudiRiyalSymbol(
                          size: 16,
                          color: AppColors.accentGold,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),

              // Add to Cart Primary Button
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryMauve,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _isSubmitting
                        ? null
                        : () {
                            if (!isAuthenticated) {
                              context.push('/login');
                              return;
                            }
                            final isCar =
                                serviceType.toLowerCase().contains('car') ||
                                    widget.draft?.serviceType == 'car';

                            final currentPersonItems = isCar
                                ? [
                                    BookingPersonItem(
                                      name: isAr
                                          ? 'إيجار السيارة ($_adultsCount سيارة)'
                                          : 'Car Rental ($_adultsCount cars)',
                                      price: adultPrice,
                                      quantity: _adultsCount,
                                    ),
                                  ]
                                : [
                                    BookingPersonItem(
                                      name: isAr
                                          ? 'البالغين (من 17 سنة فما فوق)'
                                          : 'Adults (17+ years)',
                                      price: adultPrice,
                                      quantity: _adultsCount,
                                    ),
                                    if (_childrenCount > 0)
                                      BookingPersonItem(
                                        name: isAr
                                            ? 'الأطفال (أقل من 17 سنة)'
                                            : 'Children (under 17 years)',
                                        price: childPrice,
                                        quantity: _childrenCount,
                                      ),
                                  ];

                            _handleAddToCart(
                              serviceId: serviceId,
                              serviceType: serviceType,
                              title: title,
                              guests: _adultsCount + _childrenCount,
                              personItems: currentPersonItems,
                              extraItems: extraItems,
                              finalTotal: finalTotal,
                              isAr: isAr,
                              isDark: isDark,
                              imageUrl: imageUrl,
                              location: location,
                            );
                          },
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                    !isAuthenticated
                                        ? Icons.login_rounded
                                        : Icons.add_shopping_cart_rounded,
                                    size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  !isAuthenticated
                                      ? (isAr
                                          ? 'تسجيل الدخول للمتابعة'
                                          : 'Sign in to Proceed')
                                      : (isAr
                                          ? 'إضافة إلى السلة'
                                          : 'Add to Cart'),
                                  style: GoogleFonts.cairo(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    height: 1.25,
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
        ],
      ),
    );
  }
}
