import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:modeef/core/errors/failure.dart';
import 'package:modeef/features/auth/data/models/user_model.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/widgets/saudi_riyal_symbol.dart';
import '../../auth/auth_provider.dart';
import '../../cart/data/cart_repository.dart';
import '../data/order_repository.dart';

class OrderDetailScreen extends ConsumerStatefulWidget {
  final String orderCode;

  const OrderDetailScreen({super.key, required this.orderCode});

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  bool _isCancelling = false;
  bool _isRetrying = false;

  String _formatDateTime(String? raw) {
    if (raw == null || raw.isEmpty) return '—';
    try {
      final dt = DateTime.parse(raw).toLocal();
      final day = dt.day.toString().padLeft(2, '0');
      final month = dt.month.toString().padLeft(2, '0');
      final year = dt.year.toString();
      final hour = dt.hour > 12
          ? (dt.hour - 12).toString().padLeft(2, '0')
          : (dt.hour == 0 ? '12' : dt.hour.toString().padLeft(2, '0'));
      final minute = dt.minute.toString().padLeft(2, '0');
      final ampm = dt.hour >= 12 ? 'م' : 'ص';
      return '$day/$month/$year - $hour:$minute $ampm';
    } catch (_) {
      return raw.length > 19 ? raw.substring(0, 19) : raw;
    }
  }

  void _copyToClipboard(BuildContext context, String text, bool isAr) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isAr ? 'تم نسخ رقم الطلب بنجاح' : 'Order code copied to clipboard',
          style: GoogleFonts.cairo(),
        ),
        backgroundColor: AppColors.primaryMauve,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(localeProvider);
    final isAr = currentLocale.languageCode == 'ar' ||
        Directionality.of(context) == TextDirection.rtl ||
        Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Authentic Modeef Design Palette (Royal Mauve & Heritage Amber Gold)
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final cardAltBg = isDark ? AppColors.darkCardAlt : AppColors.lightCardAlt;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final brandColor = AppColors.primaryMauve;
    final goldColor = AppColors.accentGold;
    final successColor = AppColors.success;
    final errorColor = AppColors.error;

    final orderAsync = ref.watch(orderDetailProvider(widget.orderCode));
    final authState = ref.watch(authProvider);
    final user = authState.user;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          isAr ? 'تفاصيل الطلب' : 'Order Details',
          style: GoogleFonts.cairo(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        leading: IconButton(
          icon: Icon(
            isAr
                ? Icons.arrow_back_ios_rounded
                : Icons.arrow_forward_ios_rounded,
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
        actions: [
          IconButton(
            icon: Icon(Icons.copy_rounded, color: goldColor, size: 20),
            tooltip: isAr ? 'نسخ رقم الطلب' : 'Copy Code',
            onPressed: () => _copyToClipboard(context, widget.orderCode, isAr),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: brandColor,
        onRefresh: () async {
          try {
            await ref.refresh(orderDetailProvider(widget.orderCode).future);
          } catch (_) {
            ref.invalidate(orderDetailProvider(widget.orderCode));
          }
        },
        child: orderAsync.when(
          data: (order) {
            final isCancelled = order.isCancelled;
            final isFailed = order.isFailed;
            final isPaid = order.isPaid;
            final isCompleted = order.isCompleted;
            final isProcessing = order.isProcessing;
            final isUnpaid = order.isUnpaid || order.isAwaitingPayment;
            final isConfirmed =
                (isPaid || isCompleted) && !isCancelled && !isFailed;
            final statusText = order.localizedStatus(isAr);

            final Color heroColor;
            final IconData heroIcon;
            if (isFailed) {
              heroColor = errorColor;
              heroIcon = Icons.error_outline_rounded;
            } else if (isCancelled) {
              heroColor = errorColor;
              heroIcon = Icons.close_rounded;
            } else if (isConfirmed) {
              heroColor = successColor;
              heroIcon = Icons.check_rounded;
            } else if (isProcessing) {
              heroColor = goldColor;
              heroIcon = Icons.hourglass_top_rounded;
            } else if (isUnpaid) {
              heroColor = const Color(0xFFEA580C);
              heroIcon = Icons.pending_actions_rounded;
            } else {
              heroColor = goldColor;
              heroIcon = Icons.access_time_rounded;
            }

            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 8),

                  // 1. Big Hero Status Icon
                  Container(
                    width: 74,
                    height: 74,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: heroColor.withValues(alpha: 0.12),
                      border: Border.all(
                        color: heroColor.withValues(alpha: 0.35),
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: heroColor,
                        ),
                        child: Icon(
                          heroIcon,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2. Headline: الطلب – ملغي / الطلب – مكتمل / الطلب – قيد المعالجة
                  Text(
                    isFailed
                        ? (isAr
                            ? 'الطلب – فشل السداد'
                            : 'Order – Payment Failed')
                        : (isCancelled
                            ? (isAr ? 'الطلب – ملغي' : 'Order – Cancelled')
                            : (isConfirmed
                                ? (isAr ? 'الطلب – مكتمل' : 'Order – Completed')
                                : (isProcessing
                                    ? (isAr
                                        ? 'الطلب – قيد المعالجة'
                                        : 'Order – Processing')
                                    : statusText))),
                    style: GoogleFonts.cairo(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),

                  // 3. Subtitle description
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      isFailed
                          ? (order.paymentError != null &&
                                  order.paymentError!.isNotEmpty
                              ? order.paymentError!
                              : (isAr
                                  ? 'فشلت عملية الدفع وتمت إعادة العناصر إلى سلتك.'
                                  : 'Payment failed and items were returned to your cart.'))
                          : (isCancelled
                              ? (order.paymentError != null &&
                                      order.paymentError!.isNotEmpty
                                  ? order.paymentError!
                                  : (isAr
                                      ? 'للأسف تم إلغاء طلبك وتمت إعادة العناصر إلى سلتك.'
                                      : 'Your order was cancelled and items returned to your cart.'))
                              : (order.message != null &&
                                      order.message!.isNotEmpty
                                  ? order.message!
                                  : (isProcessing
                                      ? (isAr
                                          ? 'طلبك قيد المعالجة حالياً. سنقوم بإشعارك فور اكتمال التأكيد.'
                                          : 'Your order is currently processing. We will notify you once confirmed.')
                                      : (isUnpaid
                                          ? (isAr
                                              ? 'بانتظار إتمام عملية الدفع لتأكيد الطلب.'
                                              : 'Awaiting payment completion to confirm your order.')
                                          : (isAr
                                              ? 'تم استلام وتأكيد سداد طلبك بنجاح. شكراً لتسوقك معنا!'
                                              : 'Your payment was completed successfully. Thank you for shopping with us!'))))),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.cairo(
                        fontSize: 12.5,
                        color: textSub,
                        height: 1.45,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 4. Order Code line with copy action
                  GestureDetector(
                    onTap: () => _copyToClipboard(context, order.code, isAr),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 5),
                      decoration: BoxDecoration(
                        color: cardAltBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: cardBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${isAr ? "الطلب:" : "Order:"} #${order.code.length > 22 ? "${order.code.substring(0, 20)}..." : order.code}',
                            style: GoogleFonts.cairo(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(Icons.copy_rounded, size: 14, color: brandColor),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),

                  // 5. Horizontal Stepper: السلة -> إتمام الطلب -> التأكيد
                  _buildStepper(
                    order: order,
                    isAr: isAr,
                    brandColor: brandColor,
                    successColor: successColor,
                    errorColor: errorColor,
                  ),
                  const SizedBox(height: 26),

                  // 6. Card 1: تفاصيل الطلب (Order Details Table)
                  _buildOrderDetailsCard(
                    order: order,
                    isAr: isAr,
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textPrimary: textPrimary,
                    textSub: textSub,
                    brandColor: brandColor,
                    goldColor: goldColor,
                    successColor: successColor,
                  ),
                  const SizedBox(height: 16),

                  // 7. Card 2: العميل والدفع (Customer & Payment Info Card)
                  _buildCustomerAndPaymentCard(
                    order: order,
                    user: user,
                    isAr: isAr,
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textPrimary: textPrimary,
                    textSub: textSub,
                    brandColor: brandColor,
                    successColor: successColor,
                    errorColor: errorColor,
                  ),
                  const SizedBox(height: 24),

                  // 8. Action Operations (Pay Again / Continue Shopping / Cancel)
                  if (order.canBeRetried) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: (_isRetrying || _isCancelling)
                            ? null
                            : () => _handlePayAgain(context, order, isAr),
                        icon: _isRetrying
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.replay_rounded, size: 20),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isAr
                                ? 'إعادة الطلب ومتابعة الدفع'
                                : 'Pay Again / Retry Order',
                            style: GoogleFonts.cairo(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              height: 1.25,
                            ),
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: goldColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Cancel Order Button (if awaiting payment and not cancelled/completed)
                  if (order.isAwaitingPayment &&
                      !order.isCancelled &&
                      !order.isCompleted) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: (_isRetrying || _isCancelling)
                            ? null
                            : () => _handleCancelOrder(
                                  context,
                                  order,
                                  isAr,
                                  isDark,
                                  textPrimary,
                                  textSub,
                                ),
                        icon: _isCancelling
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.error,
                                ),
                              )
                            : const Icon(Icons.cancel_outlined,
                                size: 19, color: AppColors.error),
                        label: Text(
                          isAr ? 'إلغاء الطلب' : 'Cancel Order',
                          style: GoogleFonts.cairo(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.error,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(
                              color: AppColors.error, width: 1.2),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // 9. Main Continue Shopping Button (Royal Mauve brand theme)
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () {
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        } else {
                          context.go('/discover');
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: brandColor,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.shopping_bag_outlined,
                                size: 19, color: Colors.white),
                            const SizedBox(width: 8),
                            Text(
                              isAr ? 'مواصلة التسوق >' : 'Continue Shopping >',
                              style: GoogleFonts.cairo(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                height: 1.25,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
          loading: () => Center(
            child: CircularProgressIndicator(color: brandColor),
          ),
          error: (err, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline_rounded,
                      size: 54, color: errorColor),
                  const SizedBox(height: 14),
                  Text(
                    isAr
                        ? 'تعذر جلب تفاصيل هذا الطلب'
                        : 'Failed to load order receipt',
                    style: GoogleFonts.cairo(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isAr
                        ? 'يرجى التحقق من الاتصال بالإنترنت والمحاولة مجدداً'
                        : 'Please check your connection and retry',
                    style: GoogleFonts.cairo(fontSize: 12, color: textSub),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: () =>
                        ref.invalidate(orderDetailProvider(widget.orderCode)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: brandColor,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(
                      isAr ? 'إعادة المحاولة' : 'Retry',
                      style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Horizontal Stepper with Modeef Brand & Status Colors
  Widget _buildStepper({
    required OrderDetailModel order,
    required bool isAr,
    required Color brandColor,
    required Color successColor,
    required Color errorColor,
  }) {
    final isCancelled = order.isCancelled;
    final isFailed = order.isFailed;
    final isConfirmed =
        (order.isPaid || order.isCompleted) && !isCancelled && !isFailed;
    final isProcessing = order.isProcessing;
    final isUnpaid = order.isUnpaid || order.isAwaitingPayment;

    final step1Title = isAr ? 'السلة' : 'Cart';
    final step2Title = isAr ? 'إتمام الطلب' : 'Checkout';

    final Color step3Color;
    final IconData step3Icon;
    final String step3Title;
    final Color line2Color;

    if (isFailed) {
      step3Color = errorColor;
      step3Icon = Icons.error_outline_rounded;
      step3Title = isAr ? 'فشل' : 'Failed';
      line2Color = errorColor.withValues(alpha: 0.6);
    } else if (isCancelled) {
      step3Color = errorColor;
      step3Icon = Icons.close_rounded;
      step3Title = isAr ? 'ملغي' : 'Cancelled';
      line2Color = errorColor.withValues(alpha: 0.6);
    } else if (isConfirmed) {
      step3Color = successColor;
      step3Icon = Icons.check_rounded;
      step3Title = isAr ? 'التأكيد' : 'Confirmation';
      line2Color = successColor;
    } else if (isProcessing) {
      step3Color = AppColors.accentGold;
      step3Icon = Icons.hourglass_top_rounded;
      step3Title = isAr ? 'قيد المعالجة' : 'Processing';
      line2Color = AppColors.accentGold.withValues(alpha: 0.45);
    } else if (isUnpaid) {
      step3Color = const Color(0xFFEA580C);
      step3Icon = Icons.pending_actions_rounded;
      step3Title = isAr ? 'بانتظار الدفع' : 'Unpaid';
      line2Color = const Color(0xFFEA580C).withValues(alpha: 0.45);
    } else {
      step3Color = AppColors.accentGold;
      step3Icon = Icons.access_time_rounded;
      step3Title = isAr ? 'قيد التنفيذ' : 'Pending';
      line2Color = AppColors.accentGold.withValues(alpha: 0.45);
    }

    // لون الاكتمال للمراحل المكتملة (السلة وإتمام الطلب)
    final completionColor = successColor;

    return Center(
      child: SizedBox(
        width: 310,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Step 1: Cart (Completed)
            Expanded(
              child: _buildStepItem(
                icon: Icons.check_rounded,
                color: completionColor,
                label: step1Title,
                labelColor: completionColor,
                hasPreviousLine: false,
                hasNextLine: true,
                nextLineColor: completionColor,
              ),
            ),
            // Step 2: Checkout (Completed)
            Expanded(
              child: _buildStepItem(
                icon: Icons.check_rounded,
                color: completionColor,
                label: step2Title,
                labelColor: completionColor,
                hasPreviousLine: true,
                hasNextLine: true,
                previousLineColor: completionColor,
                nextLineColor: line2Color,
              ),
            ),
            // Step 3: Confirmation (Accurate dynamic status)
            Expanded(
              child: _buildStepItem(
                icon: step3Icon,
                color: step3Color,
                label: step3Title,
                labelColor: step3Color,
                hasPreviousLine: true,
                hasNextLine: false,
                previousLineColor: line2Color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepItem({
    required IconData icon,
    required Color color,
    required String label,
    required Color labelColor,
    bool hasPreviousLine = false,
    bool hasNextLine = false,
    Color? previousLineColor,
    Color? nextLineColor,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Exact height of 28px matching the circle -> perfectly centers the 2px line at y=14!
        SizedBox(
          height: 28,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: hasPreviousLine
                    ? Container(
                        height: 2,
                        margin: const EdgeInsetsDirectional.only(end: 4),
                        decoration: BoxDecoration(
                          color: previousLineColor ?? color,
                          borderRadius: BorderRadius.circular(1),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.15),
                  border: Border.all(color: color, width: 2),
                ),
                child: Center(
                  child: Icon(icon, color: color, size: 15),
                ),
              ),
              Expanded(
                child: hasNextLine
                    ? Container(
                        height: 2,
                        margin: const EdgeInsetsDirectional.only(start: 4),
                        decoration: BoxDecoration(
                          color: nextLineColor ?? color,
                          borderRadius: BorderRadius.circular(1),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.cairo(
            fontSize: 11.5,
            fontWeight: FontWeight.bold,
            color: labelColor,
          ),
        ),
      ],
    );
  }

  // Card 1: تفاصيل الطلب (Order Details Table)
  Widget _buildOrderDetailsCard({
    required OrderDetailModel order,
    required bool isAr,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSub,
    required Color brandColor,
    required Color goldColor,
    required Color successColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardBorder, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.format_list_bulleted_rounded,
                  color: brandColor, size: 20),
              const SizedBox(width: 8),
              Text(
                isAr ? 'تفاصيل الطلب' : 'Order Details',
                style: GoogleFonts.cairo(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Table column headers
          Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  isAr ? 'عنصر' : 'Item',
                  style: GoogleFonts.cairo(fontSize: 12.5, color: textSub),
                ),
              ),
              Expanded(
                flex: 4,
                child: Text(
                  isAr ? 'التفاصيل' : 'Details',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.cairo(fontSize: 12.5, color: textSub),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  isAr ? 'المجموع الفرعي' : 'Subtotal',
                  textAlign: TextAlign.end,
                  style: GoogleFonts.cairo(fontSize: 12.5, color: textSub),
                ),
              ),
            ],
          ),
          Divider(color: cardBorder, height: 22),

          // Items rows if available
          if (order.items.isNotEmpty) ...[
            ...order.items.map((item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: Text(
                        '${isAr ? "الكمية:" : "Qty:"} ${item.quantity}',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.cairo(
                          fontSize: 12.5,
                          color: textSub,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: CurrencyText(
                        '${item.total.toStringAsFixed(2)} ${isAr ? "ريال" : "SAR"}',
                        textAlign: TextAlign.end,
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
            Divider(color: cardBorder, height: 16),
          ],

          // Subtotal row
          Row(
            children: [
              const Expanded(flex: 3, child: SizedBox()),
              Expanded(
                flex: 4,
                child: Text(
                  isAr ? 'المجموع الفرعي' : 'Subtotal',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: CurrencyText(
                  '${order.subtotal.toStringAsFixed(2)} ${isAr ? "ريال" : "SAR"}',
                  textAlign: TextAlign.end,
                  style: GoogleFonts.cairo(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),

          if (order.discountAmount > 0) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(flex: 3, child: SizedBox()),
                Expanded(
                  flex: 4,
                  child: Text(
                    isAr ? 'الخصم' : 'Discount',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.cairo(
                      fontSize: 13,
                      color: successColor,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: CurrencyText(
                    '-${order.discountAmount.toStringAsFixed(2)} ${isAr ? "ريال" : "SAR"}',
                    textAlign: TextAlign.end,
                    style: GoogleFonts.cairo(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: successColor,
                    ),
                  ),
                ),
              ],
            ),
          ],

          Divider(color: cardBorder, height: 22),

          // Total row: Modeef Iconic Amber Gold color
          Row(
            children: [
              const Expanded(flex: 3, child: SizedBox()),
              Expanded(
                flex: 4,
                child: Text(
                  isAr ? 'الإجمالي' : 'Total',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.cairo(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: CurrencyText(
                  '${order.total.toStringAsFixed(2)} ${isAr ? "ريال" : "SAR"}',
                  textAlign: TextAlign.end,
                  style: GoogleFonts.cairo(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: goldColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Card 2: العميل والدفع (Customer & Payment Info Card)
  Widget _buildCustomerAndPaymentCard({
    required OrderDetailModel order,
    required UserModel? user,
    required bool isAr,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSub,
    required Color brandColor,
    required Color successColor,
    required Color errorColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardBorder, width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section 1: العميل (Customer)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.person_outline_rounded,
                        color: brandColor, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      isAr ? 'العميل' : 'Customer',
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  user?.displayName ?? (isAr ? 'عميل مضيف' : 'Customer'),
                  style: GoogleFonts.cairo(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.email_outlined, size: 13, color: textSub),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        user?.email ?? '—',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: textSub,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.phone_outlined, size: 13, color: textSub),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        (user?.phone != null && user!.phone!.isNotEmpty)
                            ? user.phone!
                            : (isAr ? 'لا يوجد هاتف' : '—'),
                        textDirection: TextDirection.ltr,
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: textSub,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Vertical divider between Customer & Payment
          Container(
            width: 1,
            height: 90,
            color: cardBorder,
            margin: const EdgeInsets.symmetric(horizontal: 14),
          ),

          // Section 2: الدفع (Payment)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.payment_rounded, color: brandColor, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      isAr ? 'الدفع' : 'Payment',
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  order.localizedGateway(isAr),
                  style: GoogleFonts.cairo(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Builder(
                  builder: (context) {
                    final badgeColor = order.statusColor();
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: badgeColor.withValues(alpha: 0.35),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        order.localizedStatus(isAr),
                        style: GoogleFonts.cairo(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: badgeColor,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 6),
                CurrencyText(
                  order.currency.toUpperCase(),
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    color: textSub,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleCancelOrder(
    BuildContext context,
    OrderDetailModel order,
    bool isAr,
    bool isDark,
    Color textPrimary,
    Color textSub,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.cancel_outlined, color: AppColors.error, size: 24),
            const SizedBox(width: 8),
            Text(
              isAr ? 'إلغاء الطلب' : 'Cancel Order',
              style: GoogleFonts.cairo(
                fontWeight: FontWeight.bold,
                fontSize: 17,
                color: textPrimary,
              ),
            ),
          ],
        ),
        content: Text(
          isAr
              ? 'هل أنت متأكد من رغبتك في إلغاء هذا الطلب؟ سيتم استرجاع المنتجات إلى سلة المشتريات.'
              : 'Are you sure you want to cancel this order? Items will be returned to your cart.',
          style: GoogleFonts.cairo(fontSize: 13.5, color: textSub, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              isAr ? 'تراجع' : 'Keep Order',
              style: GoogleFonts.cairo(
                color: textSub,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              isAr ? 'نعم، إلغاء الطلب' : 'Yes, Cancel',
              style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isCancelling = true);
    try {
      final repo = ref.read(orderRepositoryProvider);
      final res = await repo.cancelOrder(order.code);
      try {
        await ref.read(cartNotifierProvider.notifier).fetchCart();
      } catch (_) {}
      ref.invalidate(myOrdersProvider);
      ref.invalidate(orderDetailProvider(widget.orderCode));

      if (mounted) {
        final orderData = res['order'] is Map ? res['order'] as Map : null;
        if (orderData != null &&
            orderData['status']?.toString().toLowerCase() == 'paid') {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isAr
                    ? 'تم سداد هذا الطلب بالفعل ولا يمكن إلغاؤه'
                    : 'This order has already been paid and cannot be cancelled',
                style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
              ),
              backgroundColor: AppColors.success,
            ),
          );
          return;
        }

        final msg = res['message']?.toString() ??
            (isAr
                ? 'تم إلغاء الطلب بنجاح وتمت إعادة المنتجات إلى السلة'
                : 'Order cancelled successfully and items restored to cart');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              msg,
              style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
            ),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final errorMsg = e is ServerFailure
            ? e.message
            : (isAr
                ? 'تعذر إلغاء الطلب، يرجى المحاولة لاحقاً'
                : 'Failed to cancel order, please try again');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              errorMsg,
              style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCancelling = false);
      }
    }
  }

  Future<void> _handlePayAgain(
    BuildContext context,
    OrderDetailModel order,
    bool isAr,
  ) async {
    setState(() => _isRetrying = true);
    try {
      final repo = ref.read(orderRepositoryProvider);
      final res = await repo.payAgain(order.code);
      try {
        await ref.read(cartNotifierProvider.notifier).fetchCart();
      } catch (_) {}
      ref.invalidate(myOrdersProvider);
      ref.invalidate(orderDetailProvider(widget.orderCode));

      if (mounted) {
        final orderData = res['order'] is Map ? res['order'] as Map : null;
        if (orderData != null &&
            orderData['status']?.toString().toLowerCase() == 'paid') {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isAr
                    ? 'تم سداد هذا الطلب بالفعل'
                    : 'This order has already been paid',
                style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
              ),
              backgroundColor: AppColors.success,
            ),
          );
          return;
        }

        final msg = res['message']?.toString() ??
            (isAr
                ? 'تمت إضافة عناصر الطلب إلى سلتك، يمكنك المتابعة للدفع'
                : 'Items added to your cart, proceed to checkout');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              msg,
              style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
            ),
            backgroundColor: AppColors.primaryMauve,
            duration: const Duration(seconds: 3),
          ),
        );
        context.push('/cart');
      }
    } catch (e) {
      if (mounted) {
        final errorMsg = e is ServerFailure
            ? e.message
            : (isAr
                ? 'تعذر إعادة فتح الطلب، يرجى المحاولة لاحقاً'
                : 'Failed to retry order, please try again');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              errorMsg,
              style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRetrying = false);
      }
    }
  }
}
