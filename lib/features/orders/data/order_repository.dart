import 'dart:convert';
import 'dart:developer';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_response_handler.dart';
import 'order_models.dart';

export 'order_models.dart';

abstract class OrderRepository {
  Future<List<OrderSummaryModel>> getMyOrders({int limit = 30, int page = 1});
  Future<OrderDetailModel> getOrderDetail(String orderCode);
  Future<void> saveLocalOrder(OrderSummaryModel order);
  Future<Map<String, dynamic>> cancelOrder(String orderCode);
  Future<Map<String, dynamic>> payAgain(String orderCode);
}

class OrderRepositoryImpl implements OrderRepository {
  final Dio _dio;
  static const String _localOrdersKey = 'modeef_local_orders_v1';

  OrderRepositoryImpl(this._dio);

  @override
  Future<void> saveLocalOrder(OrderSummaryModel order) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedStr = prefs.getString(_localOrdersKey);
      List<dynamic> list = [];
      if (savedStr != null && savedStr.isNotEmpty) {
        list = jsonDecode(savedStr) as List<dynamic>;
      }
      list.removeWhere((i) => i['code'] == order.code);
      list.insert(0, {
        'code': order.code,
        'status': order.status,
        'status_text': order.statusText,
        'total': order.total,
        'currency': order.currency,
        'item_count': order.itemCount,
        'created_at': order.createdAt,
        'can_cancel': order.canCancel,
        'can_retry': order.canRetry,
        'payment_error': order.paymentError,
      });
      await prefs.setString(_localOrdersKey, jsonEncode(list));
    } catch (_) {}
  }

  @override
  Future<List<OrderSummaryModel>> getMyOrders(
      {int limit = 30, int page = 1}) async {
    List<OrderSummaryModel> remoteOrders = [];

    // 1. Fetch from /my-orders
    try {
      log('📦 [MY ORDERS] Fetching from ${ApiEndpoints.myOrders}');
      final response = await _dio.get(
        ApiEndpoints.myOrders,
        queryParameters: {'limit': limit, 'page': page},
      );
      log('📦 [MY ORDERS] Response: ${response.data}');

      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }

      final list = ApiResponseHandler.extractList(data);
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          try {
            remoteOrders.add(OrderSummaryModel.fromJson(item));
          } catch (e) {
            log('⚠️ [MY ORDERS] Parse error for item: $e');
          }
        }
      }
    } catch (e) {
      log('❌ [MY ORDERS] Dio error: $e');
    }

    // 2. Fetch locally stored orders (fresh checkout fallback)
    List<OrderSummaryModel> localOrders = [];
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedStr = prefs.getString(_localOrdersKey);
      if (savedStr != null && savedStr.isNotEmpty) {
        final list = jsonDecode(savedStr) as List<dynamic>;
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            localOrders.add(OrderSummaryModel.fromJson(item));
          }
        }
      }
    } catch (_) {}

    // 3. Merge & deduplicate by code
    final Map<String, OrderSummaryModel> combined = {};
    for (final o in remoteOrders) {
      combined[o.code] = o;
    }
    for (final o in localOrders) {
      combined.putIfAbsent(o.code, () => o);
    }

    return combined.values.toList();
  }

  @override
  Future<OrderDetailModel> getOrderDetail(String orderCode) async {
    try {
      log('🔍 [ORDER DETAIL] Fetching from ${ApiEndpoints.orderDetail(orderCode)}');
      final response = await _dio.get(ApiEndpoints.orderDetail(orderCode));
      log('🔍 [ORDER DETAIL] Response: ${response.data}');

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
      final detail = OrderDetailModel.fromJson(map);

      // Sync updated status to local orders cache
      try {
        final prefs = await SharedPreferences.getInstance();
        final savedStr = prefs.getString(_localOrdersKey);
        if (savedStr != null && savedStr.isNotEmpty) {
          final list = jsonDecode(savedStr) as List<dynamic>;
          for (var item in list) {
            if (item is Map && item['code'] == detail.code) {
              item['status'] = detail.status;
              item['status_text'] = detail.statusText;
              item['can_cancel'] = detail.canCancel;
              item['can_retry'] = detail.canRetry;
              item['payment_error'] = detail.paymentError;
            }
          }
          await prefs.setString(_localOrdersKey, jsonEncode(list));
        }
      } catch (_) {}

      return detail;
    } on DioException catch (e) {
      log('❌ [ORDER DETAIL] DioException: ${e.response?.data}');
      throw ServerFailure.fromDioException(e);
    }
  }

  @override
  Future<Map<String, dynamic>> cancelOrder(String orderCode) async {
    try {
      log('🚫 [CANCEL ORDER] POST ${ApiEndpoints.cancelCartOrder(orderCode)}');
      final response = await _dio.post(ApiEndpoints.cancelCartOrder(orderCode));
      log('🚫 [CANCEL ORDER] Response: ${response.data}');

      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }

      final map = data is Map
          ? data.cast<String, dynamic>()
          : <String, dynamic>{};
      ApiResponseHandler.ensureSuccess(map, 'فشل إلغاء الطلب');

      // Update local cache if present
      try {
        final prefs = await SharedPreferences.getInstance();
        final savedStr = prefs.getString(_localOrdersKey);
        if (savedStr != null && savedStr.isNotEmpty) {
          final list = jsonDecode(savedStr) as List<dynamic>;
          for (var item in list) {
            if (item is Map && item['code'] == orderCode) {
              item['status'] = 'cancelled';
              item['status_text'] = 'ملغي';
              item['can_cancel'] = false;
              item['can_retry'] = true;
            }
          }
          await prefs.setString(_localOrdersKey, jsonEncode(list));
        }
      } catch (_) {}

      return map;
    } on DioException catch (e) {
      log('❌ [CANCEL ORDER] DioException: ${e.response?.data}');
      throw ServerFailure.fromDioException(e);
    }
  }

  @override
  Future<Map<String, dynamic>> payAgain(String orderCode) async {
    try {
      log('🔄 [PAY AGAIN] POST ${ApiEndpoints.payAgainCartOrder(orderCode)}');
      final response =
          await _dio.post(ApiEndpoints.payAgainCartOrder(orderCode));
      log('🔄 [PAY AGAIN] Response: ${response.data}');

      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }

      final map = data is Map
          ? data.cast<String, dynamic>()
          : <String, dynamic>{};
      ApiResponseHandler.ensureSuccess(map, 'فشل إعادة الطلب');
      return map;
    } on DioException catch (e) {
      log('❌ [PAY AGAIN] DioException: ${e.response?.data}');
      throw ServerFailure.fromDioException(e);
    }
  }
}

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  return OrderRepositoryImpl(ref.watch(dioProvider));
});

final myOrdersProvider =
    FutureProvider.autoDispose<List<OrderSummaryModel>>((ref) async {
  final repo = ref.watch(orderRepositoryProvider);
  return repo.getMyOrders();
});

final orderDetailProvider = FutureProvider.autoDispose
    .family<OrderDetailModel, String>((ref, orderCode) async {
  final repo = ref.watch(orderRepositoryProvider);
  return repo.getOrderDetail(orderCode);
});
