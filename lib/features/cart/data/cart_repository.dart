import 'dart:convert';
import 'dart:developer';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_response_handler.dart';
import '../../auth/auth_provider.dart';
import '../../booking/data/service_booking_models.dart';
import '../../orders/data/order_repository.dart';
import '../../shop/models/product_model.dart';

export '../../booking/data/service_booking_models.dart';

class CartStateModel {
  final List<ProductModel> items;
  final double subtotal;
  final double discount;
  final double total;
  final String? couponCode;

  int get itemCount => items.length;
  int get totalPieces =>
      items.fold<int>(0, (sum, i) => sum + (i.quantity > 0 ? i.quantity : 1));
  bool get hasShopProduct => items.any((item) => item.isShopProduct);

  const CartStateModel({
    this.items = const [],
    this.subtotal = 0.0,
    this.discount = 0.0,
    this.total = 0.0,
    this.couponCode,
  });

  CartStateModel copyWith({
    List<ProductModel>? items,
    double? subtotal,
    double? discount,
    double? total,
    String? couponCode,
  }) {
    return CartStateModel(
      items: items ?? this.items,
      subtotal: subtotal ?? this.subtotal,
      discount: discount ?? this.discount,
      total: total ?? this.total,
      couponCode: couponCode ?? this.couponCode,
    );
  }
}

class CartNotifier extends StateNotifier<CartStateModel> {
  final Dio _dio;
  final Ref? _ref;

  CartNotifier(this._dio, [this._ref]) : super(const CartStateModel()) {
    if (isAuthenticated) {
      fetchCart();
    }
  }

  bool get isAuthenticated =>
      _ref != null ? _ref.read(authProvider).isAuthenticated : true;

  Future<void> fetchCart({String? couponCode}) async {
    if (!isAuthenticated) return;
    try {
      final response = await _dio.get(
        ApiEndpoints.cart,
        queryParameters: {
          if (couponCode != null && couponCode.isNotEmpty)
            'coupon_code': couponCode,
        },
      );
      final data = response.data;
      if (data is Map && data['items'] is List) {
        final list = (data['items'] as List).map((e) {
          final m = e as Map<String, dynamic>;
          final service = m['service'] is Map
              ? m['service'] as Map<String, dynamic>
              : null;
          final meta =
              m['meta'] is Map ? m['meta'] as Map<String, dynamic> : null;

          final int qty = int.tryParse(m['total_guests']?.toString() ??
                  meta?['total_tickets']?.toString() ??
                  m['number']?.toString() ??
                  m['qty']?.toString() ??
                  m['quantity']?.toString() ??
                  '1') ??
              1;
          final rawPrice = m['total'] ?? m['price'] ?? service?['price'] ?? 0;
          final priceNum = double.tryParse(
                  rawPrice.toString().replaceAll(RegExp(r'[^0-9.]'), '')) ??
              0.0;

          // Extract title from service first (e.g. "متحف الحضاره و المستقبل")
          final itemTitle = service?['title']?.toString() ??
              service?['name']?.toString() ??
              m['title']?.toString() ??
              m['name']?.toString() ??
              m['service_title']?.toString() ??
              m['order_title']?.toString() ??
              '';

          final itemCat = m['object_model']?.toString() ??
              m['service_type']?.toString() ??
              service?['object_model']?.toString() ??
              '';

          final itemImg = service?['image']?.toString() ??
              service?['image_url']?.toString() ??
              m['image_url']?.toString() ??
              m['image']?.toString() ??
              '';

          // Extract ticket type name from meta if present
          final ticketTypes = meta?['ticket_types'] is List
              ? meta!['ticket_types'] as List
              : null;
          final firstTicketName = (ticketTypes != null &&
                  ticketTypes.isNotEmpty &&
                  ticketTypes.first is Map)
              ? (ticketTypes.first['name_ar']?.toString() ??
                  ticketTypes.first['name']?.toString() ??
                  '')
              : '';

          String resolvedTitle = itemTitle.trim();
          if (resolvedTitle.isEmpty) {
            final model = itemCat.toLowerCase();
            if (model.contains('museum')) {
              resolvedTitle = 'تذكرة دخول متحف';
            } else if (model.contains('event')) {
              resolvedTitle = 'تذكرة فعالية';
            } else if (model.contains('tour')) {
              resolvedTitle = 'جولة وتجربة سياحية';
            } else if (model.contains('car')) {
              resolvedTitle = 'حجز سيارة';
            } else {
              resolvedTitle = 'طلب خدمة';
            }
          }

          return ProductModel(
            id: m['id']?.toString() ?? '0',
            title: resolvedTitle,
            category: itemCat,
            storeName: 'حجز ومشتريات',
            price: '${priceNum.toStringAsFixed(2)} ﷼',
            priceNumeric: priceNum,
            originalPrice: '${priceNum.toStringAsFixed(2)} ﷼',
            rating: 5.0,
            reviewsCount: 10,
            imageUrl: itemImg,
            description: firstTicketName,
            quantity: qty,
          );
        }).toList();

        final subtotal =
            double.tryParse(data['subtotal']?.toString() ?? '0') ?? 0.0;
        final discount =
            double.tryParse(data['discount']?.toString() ?? '0') ?? 0.0;
        final total = double.tryParse(data['total']?.toString() ?? '0') ??
            subtotal - discount;

        state = CartStateModel(
          items: list,
          subtotal: subtotal,
          discount: discount,
          total: total,
          couponCode: couponCode ?? state.couponCode,
        );
      }
    } catch (_) {
      // Keep local state if server is offline
    }
  }

  void addBookingItem({
    required String id,
    required String title,
    required double total,
    required String serviceType,
    String? imageUrl,
  }) {
    final newItem = ProductModel(
      id: id,
      title: title,
      category: serviceType,
      storeName: 'حجز ومشتريات',
      price: '${total.toStringAsFixed(2)} ﷼',
      priceNumeric: total,
      originalPrice: '${total.toStringAsFixed(2)} ﷼',
      rating: 5.0,
      reviewsCount: 1,
      imageUrl: imageUrl ?? '',
      description: '',
      quantity: 1,
    );
    final updated = [...state.items, newItem];
    final subtotal = updated.fold<double>(0, (sum, i) => sum + i.priceNumeric);
    final newTotal = (subtotal - state.discount).clamp(0.0, double.infinity);
    state = state.copyWith(items: updated, subtotal: subtotal, total: newTotal);
  }

  Future<void> addItem(ProductModel product, {int quantity = 1}) async {
    final itemQty = quantity > 0 ? quantity : (product.quantity > 0 ? product.quantity : 1);
    final itemToAdd = product.copyWith(quantity: itemQty);

    final existingIndex = state.items.indexWhere((i) => i.id == product.id);
    List<ProductModel> updated;
    if (existingIndex >= 0) {
      final existingItem = state.items[existingIndex];
      final newQty =
          (existingItem.quantity > 0 ? existingItem.quantity : 1) + itemQty;
      final updatedItem = existingItem.copyWith(quantity: newQty);
      updated = List<ProductModel>.from(state.items);
      updated[existingIndex] = updatedItem;
    } else {
      updated = [...state.items, itemToAdd];
    }

    final subtotal = updated.fold<double>(
        0,
        (sum, i) =>
            sum + (i.priceNumeric * (i.quantity > 0 ? i.quantity : 1)));
    final total = (subtotal - state.discount).clamp(0.0, double.infinity);
    state = state.copyWith(items: updated, subtotal: subtotal, total: total);

    if (!isAuthenticated) return;

    try {
      final serviceId = int.tryParse(product.id) ?? 0;
      await _dio.post(
        ApiEndpoints.addToCartBooking,
        data: {
          'service_id': serviceId,
          'service_type': 'product',
          'qty': itemQty,
        },
      );
    } catch (_) {}
  }

  Future<void> removeItem(int index) async {
    if (index < 0 || index >= state.items.length) return;
    final item = state.items[index];
    final updated = List<ProductModel>.from(state.items)..removeAt(index);
    final subtotal = updated.fold<double>(
        0,
        (sum, i) =>
            sum + (i.priceNumeric * (i.quantity > 0 ? i.quantity : 1)));
    final total = (subtotal - state.discount).clamp(0.0, double.infinity);
    state = state.copyWith(items: updated, subtotal: subtotal, total: total);

    if (!isAuthenticated) return;

    try {
      final itemId = int.tryParse(item.id) ?? item.id;
      await _dio.post(
        ApiEndpoints.removeCartItem,
        data: {'item_id': itemId},
      );
    } catch (_) {}
  }

  void updateQuantity(int index, int delta) {
    if (index < 0 || index >= state.items.length) return;
    final item = state.items[index];
    final currentQty = item.quantity > 0 ? item.quantity : 1;
    final newQty = currentQty + delta;
    if (newQty <= 0) {
      removeItem(index);
      return;
    }
    final updatedItem = item.copyWith(quantity: newQty);
    final updated = List<ProductModel>.from(state.items);
    updated[index] = updatedItem;
    final subtotal = updated.fold<double>(
        0,
        (sum, i) =>
            sum + (i.priceNumeric * (i.quantity > 0 ? i.quantity : 1)));
    final total = (subtotal - state.discount).clamp(0.0, double.infinity);
    state = state.copyWith(items: updated, subtotal: subtotal, total: total);

    if (!isAuthenticated) return;

    try {
      final itemId = int.tryParse(item.id) ?? item.id;
      _dio.post(
        ApiEndpoints.updateCartItem,
        data: {'item_id': itemId, 'qty': newQty},
      );
    } catch (_) {}
  }

  Future<String?> applyCoupon(String code) async {
    final cleanCode = code.trim();
    if (cleanCode.isEmpty) {
      return 'يرجى إدخال رمز الكوبون';
    }
    if (!isAuthenticated) {
      return 'يرجى تسجيل الدخول أولاً لتطبيق الكوبون';
    }
    try {
      final response = await _dio.post(
        ApiEndpoints.applyCoupon,
        data: {'coupon_code': cleanCode},
      );
      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }
      final map = data is Map
          ? data.cast<String, dynamic>()
          : <String, dynamic>{};

      if (map['status'] == 1 || map['status'] == true) {
        final discount =
            double.tryParse(map['discount']?.toString() ?? '0') ?? 0.0;
        final total = double.tryParse(map['total']?.toString() ?? '') ??
            (state.subtotal - discount).clamp(0.0, double.infinity);
        state = state.copyWith(
          couponCode: cleanCode,
          discount: discount,
          total: total,
        );
        return null; // success
      } else {
        final msg = map['message']?.toString() ??
            map['msg']?.toString() ??
            'رمز الكوبون غير صالح أو منتهي الصلاحية';
        return msg;
      }
    } on DioException catch (e) {
      if (e.response?.data != null) {
        dynamic data = e.response!.data;
        if (data is String) {
          try {
            data = jsonDecode(data);
          } catch (_) {}
        }
        if (data is Map && data['message'] != null) {
          return data['message'].toString();
        }
      }
      return 'تعذر تطبيق الكوبون، يرجى المحاولة لاحقاً';
    } catch (_) {
      return 'تعذر تطبيق الكوبون، يرجى المحاولة لاحقاً';
    }
  }

  Future<BookingCheckoutResult> checkout(CartCheckoutRequest request) async {
    try {
      log('💳 [CART CHECKOUT] payload: ${request.toJson()}');
      final response = await _dio.post(
        ApiEndpoints.cartCheckout,
        data: request.toJson(),
      );
      log('💳 [CART CHECKOUT] response: ${response.data}');
      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }
      final map = data is Map
          ? data.cast<String, dynamic>()
          : <String, dynamic>{};

      // Handle gateway unsupported fallback retry
      if (map['status'] == 0 && map['message'] != null) {
        final msg = map['message'].toString().toLowerCase();
        if (msg.contains('payment method') || msg.contains('gateway')) {
          if (request.paymentGateway == 'offline') {
            log('🔄 [CART CHECKOUT] Retrying with "offline_payment" gateway...');
            return await checkout(request.copyWith(paymentGateway: 'offline_payment'));
          } else if (request.paymentGateway == 'offline_payment') {
            log('🔄 [CART CHECKOUT] Retrying with "offline" gateway...');
            return await checkout(request.copyWith(paymentGateway: 'offline'));
          }
        }
      }

      ApiResponseHandler.ensureSuccess(map, 'فشل إتمام الشراء والدفع');
      final result = BookingCheckoutResult.fromJson(map);
      if (result.orderCode != null && result.orderCode!.isNotEmpty) {
        final rawTotal = map['total'] ?? map['subtotal'] ?? 0;
        final total = double.tryParse(
                rawTotal.toString().replaceAll(RegExp(r'[^0-9.]'), '')) ??
            0.0;
        OrderRepositoryImpl(_dio)
            .saveLocalOrder(
              OrderSummaryModel(
                code: result.orderCode!,
                status: map['status']?.toString() ?? 'unpaid',
                statusText: map['status_text']?.toString() ?? 'غير مدفوع',
                total: total,
                currency: 'SAR',
                itemCount: 1,
                createdAt: DateTime.now().toIso8601String(),
              ),
            )
            .ignore();
      }
      if (result.isSuccess && result.redirectUrl == null) {
        clearCart();
      }
      return result;
    } on DioException catch (e) {
      log('❌ [CART CHECKOUT] DioException: ${e.response?.data}');
      if (e.response?.data != null) {
        dynamic data = e.response!.data;
        if (data is String) {
          try {
            data = jsonDecode(data);
          } catch (_) {}
        }
        if (data is Map<String, dynamic>) {
          final msg = data['message']?.toString() ?? '';
          if (msg.toLowerCase().contains('payment method') ||
              msg.toLowerCase().contains('gateway')) {
            if (request.paymentGateway == 'offline') {
              log('🔄 [CART CHECKOUT] DioException: Retrying with "offline_payment"...');
              return await checkout(request.copyWith(paymentGateway: 'offline_payment'));
            } else if (request.paymentGateway == 'offline_payment') {
              log('🔄 [CART CHECKOUT] DioException: Retrying with "offline"...');
              return await checkout(request.copyWith(paymentGateway: 'offline'));
            }
          }
          final extracted = ApiResponseHandler.extractErrorMessage(data);
          throw ServerFailure(extracted);
        }
      }
      throw ServerFailure.fromDioException(e);
    }
  }

  void clearCart() {
    state = const CartStateModel();
  }
}

// ==========================================
// Cart Repository Interface & Implementation
// ==========================================
abstract class CartRepository {
  Future<Map<String, dynamic>> getCart({String? couponCode});
  Future<Map<String, dynamic>> applyCoupon(String couponCode);
  Future<Map<String, dynamic>> updateCartItem(
      {required int itemId, required int qty});
  Future<Map<String, dynamic>> removeCartItem(int itemId);
  Future<BookingCheckoutResult> checkout(CartCheckoutRequest request);
  Future<Map<String, dynamic>> getOrderDetail(String orderCode);
  Future<Map<String, dynamic>> getMyOrders({int limit = 15, int page = 1});
}

class CartRepositoryImpl implements CartRepository {
  final Dio _dio;
  final Ref? _ref;

  CartRepositoryImpl(this._dio, [this._ref]);

  bool get isAuthenticated =>
      _ref != null ? _ref.read(authProvider).isAuthenticated : true;

  @override
  Future<Map<String, dynamic>> getCart({String? couponCode}) async {
    if (!isAuthenticated) {
      return {'status': 1, 'items': [], 'subtotal': 0, 'total': 0};
    }
    try {
      final response = await _dio.get(
        ApiEndpoints.cart,
        queryParameters: {
          if (couponCode != null && couponCode.isNotEmpty)
            'coupon_code': couponCode,
        },
      );
      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }
      final map = data is Map
          ? data.cast<String, dynamic>()
          : <String, dynamic>{};
      ApiResponseHandler.ensureSuccess(map, 'فشل جلب محتويات السلة');
      return map;
    } on DioException catch (e) {
      throw ServerFailure.fromDioException(e);
    }
  }

  @override
  Future<Map<String, dynamic>> applyCoupon(String couponCode) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.applyCoupon,
        data: {'coupon_code': couponCode},
      );
      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }
      final map = data is Map
          ? data.cast<String, dynamic>()
          : <String, dynamic>{};
      ApiResponseHandler.ensureSuccess(map, 'فشل تطبيق الكوبون');
      return map;
    } on DioException catch (e) {
      throw ServerFailure.fromDioException(e);
    }
  }

  @override
  Future<Map<String, dynamic>> updateCartItem(
      {required int itemId, required int qty}) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.updateCartItem,
        data: {'item_id': itemId, 'qty': qty},
      );
      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }
      final map = data is Map
          ? data.cast<String, dynamic>()
          : <String, dynamic>{};
      ApiResponseHandler.ensureSuccess(map, 'فشل تعديل كمية المنتج');
      return map;
    } on DioException catch (e) {
      throw ServerFailure.fromDioException(e);
    }
  }

  @override
  Future<Map<String, dynamic>> removeCartItem(int itemId) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.removeCartItem,
        data: {'item_id': itemId},
      );
      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }
      final map = data is Map
          ? data.cast<String, dynamic>()
          : <String, dynamic>{};
      ApiResponseHandler.ensureSuccess(map, 'فشل حذف العنصر من السلة');
      return map;
    } on DioException catch (e) {
      throw ServerFailure.fromDioException(e);
    }
  }

  @override
  Future<BookingCheckoutResult> checkout(CartCheckoutRequest request) async {
    try {
      log('💳 [CART CHECKOUT] payload: ${request.toJson()}');
      final response = await _dio.post(
        ApiEndpoints.cartCheckout,
        data: request.toJson(),
      );
      log('💳 [CART CHECKOUT] response: ${response.data}');
      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }
      final map = data is Map
          ? data.cast<String, dynamic>()
          : <String, dynamic>{};

      // Handle gateway unsupported fallback retry
      if (map['status'] == 0 && map['message'] != null) {
        final msg = map['message'].toString().toLowerCase();
        if (msg.contains('payment method') || msg.contains('gateway')) {
          if (request.paymentGateway == 'offline') {
            log('🔄 [CART CHECKOUT] Retrying with "offline_payment" gateway...');
            return await checkout(request.copyWith(paymentGateway: 'offline_payment'));
          } else if (request.paymentGateway == 'offline_payment') {
            log('🔄 [CART CHECKOUT] Retrying with "offline" gateway...');
            return await checkout(request.copyWith(paymentGateway: 'offline'));
          }
        }
      }

      ApiResponseHandler.ensureSuccess(map, 'فشل إتمام الشراء والدفع');
      final result = BookingCheckoutResult.fromJson(map);
      if (result.orderCode != null && result.orderCode!.isNotEmpty) {
        final rawTotal = map['total'] ?? map['subtotal'] ?? 0;
        final total = double.tryParse(
                rawTotal.toString().replaceAll(RegExp(r'[^0-9.]'), '')) ??
            0.0;
        OrderRepositoryImpl(_dio)
            .saveLocalOrder(
              OrderSummaryModel(
                code: result.orderCode!,
                status: map['status']?.toString() ?? 'unpaid',
                statusText: map['status_text']?.toString() ?? 'غير مدفوع',
                total: total,
                currency: 'SAR',
                itemCount: 1,
                createdAt: DateTime.now().toIso8601String(),
              ),
            )
            .ignore();
      }
      return result;
    } on DioException catch (e) {
      log('❌ [CART CHECKOUT] DioException: ${e.response?.data}');
      if (e.response?.data != null) {
        dynamic data = e.response!.data;
        if (data is String) {
          try {
            data = jsonDecode(data);
          } catch (_) {}
        }
        if (data is Map<String, dynamic>) {
          final msg = data['message']?.toString() ?? '';
          if (msg.toLowerCase().contains('payment method') ||
              msg.toLowerCase().contains('gateway')) {
            if (request.paymentGateway == 'offline') {
              log('🔄 [CART CHECKOUT] DioException: Retrying with "offline_payment"...');
              return await checkout(request.copyWith(paymentGateway: 'offline_payment'));
            } else if (request.paymentGateway == 'offline_payment') {
              log('🔄 [CART CHECKOUT] DioException: Retrying with "offline"...');
              return await checkout(request.copyWith(paymentGateway: 'offline'));
            }
          }
          final extracted = ApiResponseHandler.extractErrorMessage(data);
          throw ServerFailure(extracted);
        }
      }
      throw ServerFailure.fromDioException(e);
    }
  }

  @override
  Future<Map<String, dynamic>> getOrderDetail(String orderCode) async {
    try {
      final response = await _dio.get(ApiEndpoints.orderDetail(orderCode));
      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }
      final map = data is Map
          ? data.cast<String, dynamic>()
          : <String, dynamic>{};
      ApiResponseHandler.ensureSuccess(map, 'فشل جلب تفاصيل الطلب');
      return map;
    } on DioException catch (e) {
      throw ServerFailure.fromDioException(e);
    }
  }

  @override
  Future<Map<String, dynamic>> getMyOrders(
      {int limit = 15, int page = 1}) async {
    try {
      final response = await _dio.get(
        ApiEndpoints.myOrders,
        queryParameters: {'limit': limit, 'page': page},
      );
      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }
      final map = data is Map
          ? data.cast<String, dynamic>()
          : <String, dynamic>{};
      ApiResponseHandler.ensureSuccess(map, 'فشل جلب قائمة الطلبات');
      return map;
    } on DioException catch (e) {
      throw ServerFailure.fromDioException(e);
    }
  }
}

final cartRepositoryProvider = Provider<CartRepository>((ref) {
  return CartRepositoryImpl(ref.watch(dioProvider), ref);
});

final cartNotifierProvider =
    StateNotifierProvider<CartNotifier, CartStateModel>((ref) {
  final notifier = CartNotifier(ref.watch(dioProvider), ref);

  ref.listen<AuthState>(authProvider, (previous, next) {
    if (previous?.isAuthenticated != true && next.isAuthenticated) {
      notifier.fetchCart();
    } else if (previous?.isAuthenticated == true && !next.isAuthenticated) {
      notifier.clearCart();
    }
  });

  return notifier;
});
