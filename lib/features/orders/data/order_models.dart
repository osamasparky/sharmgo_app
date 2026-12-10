import 'package:material_ui/material_ui.dart';
import '../../../core/constants/app_colors.dart';

/// Summary model for orders list returned by GET /my-orders
class OrderSummaryModel {
  final String code;
  final String status;
  final String statusText;
  final double total;
  final String currency;
  final int itemCount;
  final String createdAt;
  final bool canCancel;
  final bool canRetry;
  final String? paymentError;

  const OrderSummaryModel({
    required this.code,
    required this.status,
    required this.statusText,
    required this.total,
    this.currency = 'SAR',
    required this.itemCount,
    required this.createdAt,
    this.canCancel = false,
    this.canRetry = false,
    this.paymentError,
  });

  factory OrderSummaryModel.fromJson(Map<String, dynamic> json) {
    final rawTotal = json['total'] ?? json['price'] ?? 0;
    final total = double.tryParse(
            rawTotal.toString().replaceAll(RegExp(r'[^0-9.]'), '')) ??
        0.0;
    final rawCount =
        json['item_count'] ?? json['items_count'] ?? json['quantity'] ?? 1;
    final count = int.tryParse(rawCount.toString()) ?? 1;

    final canCancel = json['can_cancel'] == true ||
        json['can_cancel'] == 1 ||
        json['can_cancel'] == '1';
    final canRetry = json['can_retry'] == true ||
        json['can_retry'] == 1 ||
        json['can_retry'] == '1';

    return OrderSummaryModel(
      code: json['code']?.toString() ??
          json['order_code']?.toString() ??
          json['id']?.toString() ??
          '',
      status: json['status']?.toString() ?? 'pending',
      statusText:
          json['status_text']?.toString() ?? json['status']?.toString() ?? '',
      total: total,
      currency: json['currency']?.toString().toUpperCase() ?? 'SAR',
      itemCount: count,
      createdAt: json['created_at']?.toString() ?? '',
      canCancel: canCancel,
      canRetry: canRetry,
      paymentError: json['payment_error']?.toString(),
    );
  }

  bool get isPaid => status.toLowerCase() == 'paid';
  bool get isProcessing => status.toLowerCase() == 'processing';
  bool get isUnpaid => status.toLowerCase() == 'unpaid';
  bool get isCompleted =>
      status.toLowerCase() == 'completed' || status.toLowerCase() == 'complete';
  bool get isCancelled =>
      status.toLowerCase() == 'cancelled' ||
      status.toLowerCase() == 'rejected';
  bool get isFailed => status.toLowerCase() == 'failed';

  bool get isAwaitingPayment {
    if (isCompleted || isCancelled || isPaid || isFailed) return false;
    final s = status.toLowerCase().trim();
    final st = statusText.toLowerCase().trim();
    if (s == 'unpaid' ||
        s == 'pending' ||
        s == 'pending_payment' ||
        s == 'awaiting_payment' ||
        s == 'draft') {
      return true;
    }
    if (st.contains('انتظار الدفع') ||
        st.contains('بانتظار الدفع') ||
        st.contains('غير مدفوع') ||
        st.contains('unpaid') ||
        st.contains('pending')) {
      return true;
    }
    return !isProcessing;
  }

  bool get canBeCancelled =>
      canCancel || (!isCompleted && !isCancelled && !isPaid && !isFailed);

  bool get canBeRetried {
    if (isCompleted || isPaid) return false;
    return canRetry;
  }

  String localizedStatus(bool isAr) {
    final s = status.toLowerCase();
    if (s == 'paid') return isAr ? 'مدفوع' : 'Paid';
    if (s == 'processing') return isAr ? 'قيد المعالجة' : 'Processing';
    if (s == 'completed' || s == 'complete') {
      return isAr ? 'مكتمل' : 'Completed';
    }
    if (s == 'failed') {
      return isAr ? 'فشل' : 'Failed';
    }
    if (s == 'cancelled' || s == 'rejected') {
      return isAr ? 'ملغي' : 'Cancelled';
    }
    if (isAwaitingPayment) {
      return isAr ? 'في انتظار الدفع' : 'Awaiting Payment';
    }
    return statusText.isNotEmpty
        ? statusText
        : (isAr ? 'في انتظار الدفع' : 'Awaiting Payment');
  }

  Color statusColor() {
    final s = status.toLowerCase();
    if (s == 'paid' || s == 'completed' || s == 'complete') {
      return AppColors.success;
    }
    if (s == 'processing') return const Color(0xFF2563EB); // Royal Blue
    if (s == 'cancelled' || s == 'failed' || s == 'rejected') {
      return AppColors.error;
    }
    if (isAwaitingPayment) return const Color(0xFFEA580C); // Orange
    return AppColors.accentGold;
  }
}

/// Item detail model grouped under an order receipt in GET /cart-order/{code}
class OrderItemDetailModel {
  final int id;
  final String objectModel;
  final double total;
  final double price;
  final int quantity;
  final String title;
  final String? imageUrl;
  final String? location;

  const OrderItemDetailModel({
    required this.id,
    required this.objectModel,
    required this.total,
    required this.price,
    this.quantity = 1,
    required this.title,
    this.imageUrl,
    this.location,
  });

  factory OrderItemDetailModel.fromJson(Map<String, dynamic> json) {
    final service =
        json['service'] is Map ? json['service'] as Map<String, dynamic> : null;
    final meta =
        json['meta'] is Map ? json['meta'] as Map<String, dynamic> : null;

    final rawPrice = json['price'] ?? service?['price'] ?? json['total'] ?? 0;
    final price = double.tryParse(
            rawPrice.toString().replaceAll(RegExp(r'[^0-9.]'), '')) ??
        0.0;
    final rawTotal = json['total'] ?? price;
    final total = double.tryParse(
            rawTotal.toString().replaceAll(RegExp(r'[^0-9.]'), '')) ??
        price;

    final rawQty =
        json['quantity'] ?? json['number'] ?? meta?['total_tickets'] ?? 1;
    final qty = int.tryParse(rawQty.toString()) ?? 1;

    final title = service?['title']?.toString() ??
        service?['name']?.toString() ??
        json['title']?.toString() ??
        json['name']?.toString() ??
        json['service_title']?.toString() ??
        'عنصر الطلب';

    final img = service?['image']?.toString() ??
        service?['image_url']?.toString() ??
        service?['banner_image']?.toString() ??
        json['image']?.toString() ??
        json['image_url']?.toString();

    final loc = service?['location'] is Map
        ? service!['location']['name']?.toString()
        : service?['location']?.toString() ?? service?['address']?.toString();

    return OrderItemDetailModel(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      objectModel: json['object_model']?.toString() ??
          service?['object_model']?.toString() ??
          'product',
      total: total,
      price: price,
      quantity: qty,
      title: title,
      imageUrl: img,
      location: loc,
    );
  }

  String localizedModel(bool isAr) {
    final m = objectModel.toLowerCase();
    if (m == 'car') return isAr ? 'سيارة' : 'Car';
    if (m == 'tour') return isAr ? 'مسار سياحي' : 'Trail';
    if (m == 'museum') return isAr ? 'متحف' : 'Museum';
    if (m == 'event') return isAr ? 'فعالية' : 'Event';
    if (m == 'guide') return isAr ? 'مرشد سياحي' : 'Guide';
    if (m == 'product' || m == 'shop') {
      return isAr ? 'منتج متجر' : 'Shop Product';
    }
    return isAr ? 'خدمة' : 'Service';
  }

  IconData modelIcon() {
    final m = objectModel.toLowerCase();
    if (m == 'car') return Icons.directions_car_rounded;
    if (m == 'tour') return Icons.landscape_rounded;
    if (m == 'museum') return Icons.museum_rounded;
    if (m == 'event') return Icons.celebration_rounded;
    if (m == 'guide') return Icons.person_pin_rounded;
    return Icons.shopping_bag_outlined;
  }
}

/// Full receipt model returned by GET /cart-order/{order_code}
class OrderDetailModel {
  final String code;
  final String status;
  final String statusText;
  final double subtotal;
  final double discountAmount;
  final String? couponCode;
  final double total;
  final double paid;
  final String? payDate;
  final String currency;
  final String? gateway;
  final String? paymentError;
  final String createdAt;
  final List<OrderItemDetailModel> items;
  final bool canCancel;
  final bool canRetry;
  final int? cartCount;
  final String? message;

  const OrderDetailModel({
    required this.code,
    required this.status,
    required this.statusText,
    required this.subtotal,
    required this.discountAmount,
    this.couponCode,
    required this.total,
    required this.paid,
    this.payDate,
    this.currency = 'SAR',
    this.gateway,
    this.paymentError,
    this.canCancel = false,
    this.canRetry = false,
    this.cartCount,
    this.message,
    required this.createdAt,
    this.items = const [],
  });

  factory OrderDetailModel.fromJson(Map<String, dynamic> json) {
    final order = json['order'] is Map
        ? json['order'] as Map<String, dynamic>
        : (json['data'] is Map ? json['data'] as Map<String, dynamic> : json);
    final rawItems = json['items'] is List
        ? json['items'] as List
        : (order['items'] is List ? order['items'] as List : []);

    final parsedItems = rawItems
        .whereType<Map<String, dynamic>>()
        .map((e) => OrderItemDetailModel.fromJson(e))
        .toList();

    final canCancel = order['can_cancel'] == true ||
        order['can_cancel'] == 1 ||
        order['can_cancel'] == '1';
    final canRetry = order['can_retry'] == true ||
        order['can_retry'] == 1 ||
        order['can_retry'] == '1';
    final rawCartCount = json['cart_count'] ?? order['cart_count'];
    final cartCount = rawCartCount is int
        ? rawCartCount
        : int.tryParse(rawCartCount?.toString() ?? '');
    final message = json['message']?.toString() ?? order['message']?.toString();

    return OrderDetailModel(
      code: order['code']?.toString() ?? order['order_code']?.toString() ?? '',
      status: order['status']?.toString() ?? 'pending',
      statusText:
          order['status_text']?.toString() ?? order['status']?.toString() ?? '',
      subtotal: double.tryParse(order['subtotal']?.toString() ?? '0') ?? 0.0,
      discountAmount:
          double.tryParse(order['discount_amount']?.toString() ?? '0') ?? 0.0,
      couponCode: order['coupon_code']?.toString(),
      total: double.tryParse(order['total']?.toString() ?? '0') ?? 0.0,
      paid: double.tryParse(order['paid']?.toString() ?? '0') ?? 0.0,
      payDate: order['pay_date']?.toString(),
      currency: order['currency']?.toString().toUpperCase() ?? 'SAR',
      gateway: order['gateway']?.toString(),
      paymentError: order['payment_error']?.toString(),
      canCancel: canCancel,
      canRetry: canRetry,
      cartCount: cartCount,
      message: message,
      createdAt: order['created_at']?.toString() ?? '',
      items: parsedItems,
    );
  }

  bool get isPaid => status.toLowerCase() == 'paid';
  bool get isProcessing => status.toLowerCase() == 'processing';
  bool get isUnpaid => status.toLowerCase() == 'unpaid';
  bool get isCompleted =>
      status.toLowerCase() == 'completed' || status.toLowerCase() == 'complete';
  bool get isCancelled =>
      status.toLowerCase() == 'cancelled' ||
      status.toLowerCase() == 'rejected';
  bool get isFailed => status.toLowerCase() == 'failed';

  bool get isAwaitingPayment {
    if (isCompleted || isCancelled || isPaid || isFailed) return false;
    final s = status.toLowerCase().trim();
    final st = statusText.toLowerCase().trim();
    if (s == 'unpaid' ||
        s == 'pending' ||
        s == 'pending_payment' ||
        s == 'awaiting_payment' ||
        s == 'draft') {
      return true;
    }
    if (st.contains('انتظار الدفع') ||
        st.contains('بانتظار الدفع') ||
        st.contains('غير مدفوع') ||
        st.contains('unpaid') ||
        st.contains('pending')) {
      return true;
    }
    return !isProcessing;
  }

  bool get canBeCancelled =>
      canCancel || (!isCompleted && !isCancelled && !isPaid && !isFailed);

  bool get canBeRetried {
    if (isCompleted || isPaid) return false;
    return canRetry;
  }

  String localizedGateway(bool isAr) {
    if (gateway == null || gateway!.trim().isEmpty) {
      return isAr ? 'دفع إلكتروني' : 'Online Payment';
    }
    final g = gateway!.toLowerCase().trim();
    if (g == 'edfapay') return isAr ? 'إدفع باي (EdfaPay)' : 'EdfaPay';
    if (g == 'moyasar') return isAr ? 'ميسر (Moyasar)' : 'Moyasar';
    if (g == 'tamara') return isAr ? 'تمارا (Tamara)' : 'Tamara';
    if (g == 'tabby') return isAr ? 'تابي (Tabby)' : 'Tabby';
    if (g == 'apple_pay' || g == 'applepay') return 'Apple Pay';
    if (g == 'stc_pay' || g == 'stcpay') return 'STC Pay';
    if (g == 'offline_payment' || g == 'offline') {
      return isAr ? 'دفع عند الوصول' : 'Pay on Arrival';
    }
    return gateway!.toUpperCase();
  }

  String localizedPaymentStatus(bool isAr) {
    if (isCancelled) return isAr ? 'ملغي' : 'Cancelled';
    if (isPaid) return isAr ? 'مدفوع' : 'Paid';
    if (paid > 0 && paid < total) {
      return isAr
          ? 'مدفوع جزئياً (${paid.toStringAsFixed(0)} $currency)'
          : 'Partially Paid';
    }
    return isAr ? 'غير مدفوع' : 'Unpaid';
  }

  Color paymentStatusColor() {
    if (isCancelled) return AppColors.error;
    if (isPaid) return AppColors.success;
    if (paid > 0 && paid < total) return AppColors.accentGold;
    return const Color(0xFFEA580C);
  }

  String localizedStatus(bool isAr) {
    final s = status.toLowerCase();
    if (s == 'paid') return isAr ? 'مدفوع' : 'Paid';
    if (s == 'processing') return isAr ? 'قيد المعالجة' : 'Processing';
    if (s == 'completed' || s == 'complete') {
      return isAr ? 'مكتمل' : 'Completed';
    }
    if (s == 'failed') {
      return isAr ? 'فشل' : 'Failed';
    }
    if (s == 'cancelled' || s == 'rejected') {
      return isAr ? 'ملغي' : 'Cancelled';
    }
    if (isAwaitingPayment) {
      return isAr ? 'في انتظار الدفع' : 'Awaiting Payment';
    }
    return statusText.isNotEmpty
        ? statusText
        : (isAr ? 'في انتظار الدفع' : 'Awaiting Payment');
  }

  Color statusColor() {
    final s = status.toLowerCase();
    if (s == 'paid' || s == 'completed' || s == 'complete') {
      return AppColors.success;
    }
    if (s == 'processing') return const Color(0xFF2563EB);
    if (s == 'cancelled' || s == 'failed' || s == 'rejected') {
      return AppColors.error;
    }
    if (isAwaitingPayment) return const Color(0xFFEA580C);
    return AppColors.accentGold;
  }

  /// Translates payment gateway error messages to Arabic when [isAr] is true.
  /// If order is "failed", backend requires showing payment_error as it is.
  String localizedPaymentError(bool isAr) {
    if (paymentError == null || paymentError!.trim().isEmpty) return '';
    if (isFailed) {
      return paymentError!.trim();
    }
    return localizePaymentErrorMessage(paymentError, isAr);
  }

  /// Helper to localize any raw payment gateway error string to Arabic.
  static String localizePaymentErrorMessage(String? error, bool isAr) {
    if (error == null || error.trim().isEmpty) return '';
    final raw = error.trim();
    if (!isAr) return raw;

    final lower = raw.toLowerCase();

    // 1. Cancellation by user
    if (lower.contains('cancel') ||
        lower.contains('abort') ||
        lower.contains('dismiss') ||
        lower.contains('close')) {
      return 'تم إلغاء عملية الدفع من قِبل العميل.';
    }
    // 2. Insufficient balance / funds
    if (lower.contains('insufficient') ||
        lower.contains('not enough') ||
        lower.contains('low balance') ||
        lower.contains('no funds') ||
        lower.contains('balance')) {
      return 'رصيد البطاقة غير كافٍ لإتمام عملية الشراء.';
    }
    // 3. Card expired
    if (lower.contains('expire') ||
        lower.contains('expired') ||
        lower.contains('expiry')) {
      return 'بطاقة الدفع منتهية الصلاحية.';
    }
    // 4. Invalid card details / number
    if (lower.contains('invalid card') ||
        lower.contains('incorrect card') ||
        lower.contains('card number') ||
        lower.contains('invalid number') ||
        lower.contains('bad card') ||
        lower.contains('wrong card')) {
      return 'رقم بطاقة الدفع غير صحيح.';
    }
    // 5. CVV / CVC security code
    if (lower.contains('cvv') ||
        lower.contains('cvc') ||
        lower.contains('security code') ||
        lower.contains('cid')) {
      return 'رمز الأمان (CVV/CVC) غير صحيح.';
    }
    // 6. 3DS / OTP verification failure
    if (lower.contains('3ds') ||
        lower.contains('3-d') ||
        lower.contains('authenticat') ||
        lower.contains('otp') ||
        lower.contains('verification') ||
        lower.contains('secure') ||
        lower.contains('enrolled')) {
      return 'فشل التحقق الأمني (رمز التحقق OTP) أو انتهت مهلة الإدخال.';
    }
    // 7. Limit exceeded
    if (lower.contains('limit') || lower.contains('exceed')) {
      return 'تم تجاوز الحد الائتماني أو اليومي المسموح به للبطاقة.';
    }
    // 8. Fraud / Blocked / Restricted / Stolen / Lost / Suspicious
    if (lower.contains('fraud') ||
        lower.contains('block') ||
        lower.contains('restrict') ||
        lower.contains('stolen') ||
        lower.contains('lost') ||
        lower.contains('suspicious') ||
        lower.contains('risk') ||
        lower.contains('hold')) {
      return 'تم إيقاف المعاملة من قِبل البنك لأسباب أمنية. يرجى التواصل مع البنك.';
    }
    // 9. Card declined / rejected / refused / not honored / not approved
    if (lower.contains('decline') ||
        lower.contains('reject') ||
        lower.contains('refus') ||
        lower.contains('honor') ||
        lower.contains('approve') ||
        lower.contains('denied') ||
        lower.contains('deny')) {
      return 'تم رفض العملية من قِبل البنك المصدر للبطاقة. يرجى استخدام بطاقة أخرى أو مراجعة البنك.';
    }
    // 10. Timeout / Session expired
    if (lower.contains('timeout') ||
        lower.contains('timed out') ||
        lower.contains('session')) {
      return 'انتهت صلاحية جلسة الدفع، يرجى إعادة المحاولة.';
    }
    // 11. Unavailable bank issuer
    if (lower.contains('unavailable') || lower.contains('issuer')) {
      return 'خدمة البنك المصدر للبطاقة غير متاحة حالياً، يرجى المحاولة لاحقاً.';
    }
    // 12. Unsupported card type
    if (lower.contains('unsupported') ||
        lower.contains('not supported') ||
        lower.contains('not accepted')) {
      return 'نوع هذه البطاقة غير مدعوم لعملية الدفع.';
    }
    // 13. Network / Gateway / Connection error
    if (lower.contains('network') ||
        lower.contains('gateway') ||
        lower.contains('server') ||
        lower.contains('connection') ||
        lower.contains('connect') ||
        lower.contains('communication') ||
        lower.contains('socket')) {
      return 'تعذر الاتصال ببوابة الدفع، يرجى المحاولة بعد قليل.';
    }
    // 14. Duplicate transaction
    if (lower.contains('duplicate')) {
      return 'تم إرسال معاملة مكررة، يرجى التحقق من كشف حسابك البنكي.';
    }
    // 15. Generic failure / error
    if (lower.contains('fail') ||
        lower.contains('error') ||
        lower.contains('unpaid') ||
        lower.contains('pending')) {
      return 'فشلت عملية الدفع، يرجى التحقق من بيانات البطاقة والمحاولة مرة أخرى.';
    }

    // If the string is already purely Arabic without English letters, keep as is
    if (!RegExp(r'[a-zA-Z]').hasMatch(raw)) {
      return raw;
    }

    // Bulletproof Arabic fallback for any other unmapped English message
    return 'فشلت عملية الدفع. يرجى التحقق من بيانات البطاقة أو المحاولة ببطاقة أخرى.';
  }
}
