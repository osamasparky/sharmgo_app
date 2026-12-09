import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/failure.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../features/auth/auth_provider.dart';
import 'sg_models.dart';
import '../i18n/sg_i18n.dart';

class SgApiException implements Exception {
  final String message;
  final Map<String, dynamic>? errors;
  final String? code;
  SgApiException(this.message, [this.errors, this.code]);
  @override
  String toString() => message;
}

/// Thin client over the Booking Core API (see docs/api-list.md).
class SgApi {
  final Dio _dio;
  SgApi(this._dio);

  Future<Map<String, dynamic>> _req(String method, String path,
      {Map<String, dynamic>? query, Object? data}) async {
    try {
      final res = await _dio.request(path,
          queryParameters: query, data: data, options: Options(method: method));
      final body = res.data;
      final map = body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{'data': body};
      final s = map['status'];
      if (s == 0 || s == false) {
        throw SgApiException(_message(map), map['errors'] is Map ? Map<String, dynamic>.from(map['errors']) : null,
            sgStr(map['code']));
      }
      return map;
    } on DioException catch (e) {
      final d = e.response?.data;
      if (d is Map && (d['message'] != null || d['errors'] != null)) {
        final m = Map<String, dynamic>.from(d);
        throw SgApiException(_message(m), m['errors'] is Map ? Map<String, dynamic>.from(m['errors']) : null, sgStr(m['code']));
      }
      throw SgApiException(ServerFailure.fromDioException(e).message);
    }
  }

  String _message(Map<String, dynamic> m) {
    final errs = m['errors'];
    if (errs is Map && errs.isNotEmpty) {
      final first = errs.values.first;
      if (first is List && first.isNotEmpty) return first.first.toString();
      if (first != null) return first.toString();
    }
    // Some endpoints send the validation bag as `message`.
    final raw = m['message'];
    if (raw is Map && raw.isNotEmpty) {
      final first = raw.values.first;
      return first is List && first.isNotEmpty ? first.first.toString() : first.toString();
    }
    final msg = sgStr(raw);
    return msg ?? tr('حصلت مشكلة، جرّب تاني.');
  }

  Future<Map<String, dynamic>> get(String path, [Map<String, dynamic>? q]) => _req('GET', path, query: q);
  Future<Map<String, dynamic>> post(String path, [Object? data]) => _req('POST', path, data: data);
  Future<Map<String, dynamic>> delete(String path) => _req('DELETE', path);

  // ---- Auth (phone OTP) ----
  Future<Map<String, dynamic>> sendOtp(String phone, String purpose) =>
      post(ApiEndpoints.phoneOtpSend, {'phone': phone, 'purpose': purpose});

  // ---- Services ----
  Future<SgPage<SgItem>> search(String type, {Map<String, dynamic>? params, int page = 1, int limit = 12}) async {
    final q = <String, dynamic>{'page': page, 'limit': limit, ...?params}..removeWhere((k, v) => v == null || v == '');
    final m = await get('/$type/search', q);
    final items = sgList(m['data']).map((e) => SgItem.fromJson(e, type)).toList();
    return SgPage(items, sgInt(m['total'], items.length), sgInt(m['total_pages'], 1));
  }

  Future<Map<String, dynamic>> filters(String type) async => sgMap((await get('/$type/filters'))['data']);

  Future<SgDetail> detail(String type, int id) async {
    final m = await get('/$type/detail/$id');
    return SgDetail(sgMap(m['data']), type);
  }

  Future<Map<String, dynamic>> availability(String type, int id, Map<String, dynamic> q) =>
      get('/$type/availability/$id', q);

  Future<Map<String, dynamic>> boatAvailability(int id, Map<String, dynamic> q) =>
      get('/boat/availability-booking/$id', q);

  // ---- Guides ----
  Future<SgPage<SgGuide>> guides({Map<String, dynamic>? params, int page = 1, int limit = 20}) async {
    final q = <String, dynamic>{'page': page, 'limit': limit, ...?params}..removeWhere((k, v) => v == null || v == '');
    final m = await get(ApiEndpoints.guideSearch, q);
    final items = sgList(m['data']).map(SgGuide.fromJson).toList();
    return SgPage(items, sgInt(m['total'], items.length), sgInt(m['total_pages'], 1));
  }

  Future<Map<String, dynamic>> guideDetail(String id) async => sgMap((await get('/guide/detail/$id'))['data']);

  Future<List<SgItem>> guideMuseums(String id) async {
    final m = await get('/guide/detail/$id/museums');
    final d = m['data'];
    final list = d is Map ? (d['data'] ?? d['museums']) : d;
    return sgList(list).map((e) => SgItem.fromJson(e, 'museum')).toList();
  }

  // ---- Discovery ----
  Future<List<SgLocation>> locations() async {
    final m = await get(ApiEndpoints.locations, {'limit': 30});
    return sgList(m['data']).map(SgLocation.fromJson).toList();
  }

  // ---- Cart & booking ----
  Future<Map<String, dynamic>> addToCart(Map<String, dynamic> body) => post(ApiEndpoints.addToCartBooking, body);

  /// Question about a service before booking (name, email, phone, message). Works signed in or not.
  Future<Map<String, dynamic>> addEnquiry(Map<String, dynamic> body) => post(ApiEndpoints.addEnquiry, body);

  Future<SgCart> cart({String? coupon}) async =>
      SgCart.fromJson(await get(ApiEndpoints.cart, coupon == null ? null : {'coupon_code': coupon}));

  Future<void> removeCartItem(int id) => post(ApiEndpoints.removeCartItem, {'item_id': id});
  Future<void> updateCartItem(int id, int qty) => post(ApiEndpoints.updateCartItem, {'item_id': id, 'qty': qty});
  Future<Map<String, dynamic>> applyCoupon(String code) => post(ApiEndpoints.applyCoupon, {'coupon_code': code});

  Future<List<SgGateway>> gateways() async {
    final m = await get(ApiEndpoints.gateways);
    // sendSuccess() merges the gateways into the top level (no `data` wrapper).
    final d = sgMap(m['data']).isNotEmpty ? sgMap(m['data']) : m;
    return d.entries.where((e) => e.value is Map).map((e) {
      final g = sgMap(e.value);
      return SgGateway(e.key, sgStr(g['name']) ?? e.key, sgStr(g['logo']), sgBool(g['is_offline']), sgBool(g['supports_cart']));
    }).toList();
  }

  Future<Map<String, dynamic>> checkout(Map<String, dynamic> body) => post(ApiEndpoints.cartCheckout, body);

  Future<Map<String, dynamic>> order(String code) => get(ApiEndpoints.orderDetail(code));

  // ---- User ----
  Future<List<SgBooking>> bookingHistory({String? status, int page = 1}) async {
    final m = await get(ApiEndpoints.bookingHistory, {'page': page, if (status != null) 'status': status});
    return sgList(m['data']).map(SgBooking.fromJson).toList();
  }

  Future<List<Map<String, dynamic>>> myTickets() async {
    final m = await get(ApiEndpoints.myTickets);
    final d = m['data'];
    return sgList(d is Map ? d['data'] : d);
  }

  Future<List<SgItem>> wishlist() async {
    final m = await get(ApiEndpoints.wishlist);
    final d = m['data'];
    final rows = sgList(d is Map ? d['data'] : d);
    return rows.map((r) {
      final svc = sgMap(r['service']);
      final type = sgStr(r['object_model']) ?? sgStr(svc['object_model']) ?? 'tour';
      if (svc.isNotEmpty) return SgItem.fromJson({...svc, 'is_wishlist': 1}, type);
      return SgItem.fromJson({...r, 'id': r['object_id'] ?? r['id'], 'is_wishlist': 1}, type);
    }).toList();
  }

  // ---- Profile ----
  /// Raw `/auth/me` user (address, city, role_code, can_scan_tickets…).
  Future<Map<String, dynamic>> me() async => sgMap((await get(ApiEndpoints.me))['data']);

  Future<Map<String, dynamic>> updateMe(Map<String, dynamic> body) => post(ApiEndpoints.updateProfile, body);

  /// Uploads an image the user owns and returns its media id.
  Future<int> uploadImage(String path) async {
    final m = await post(ApiEndpoints.uploadMedia, FormData.fromMap({
      'type': 'image',
      'file': await MultipartFile.fromFile(path, filename: path.split(RegExp(r'[\\/]')).last),
    }));
    final id = sgInt(sgMap(m['data'])['id']);
    if (id == 0) throw SgApiException(tr('مقدرناش نرفع الصورة، جرّب تاني.'));
    return id;
  }

  // ---- Shop ----
  Future<List<SgStore>> stores() async => sgList((await get('/product/stores'))['data']).map(SgStore.fromJson).toList();

  // ---- Tickets (guest) ----
  Future<List<SgTicket>> tickets({String? orderCode, int? bookingId}) async {
    final m = await get(ApiEndpoints.myTickets, {
      if (orderCode != null) 'order_code': orderCode,
      if (bookingId != null) 'booking_id': bookingId,
    });
    return sgList(m['data']).map(SgTicket.fromJson).toList();
  }

  // ---- Tickets (provider) ----
  Future<SgPage<SgTicket>> vendorTickets(Map<String, dynamic> q) async {
    final m = await get(ApiEndpoints.manageTickets, q..removeWhere((k, v) => v == null || v == ''));
    final items = sgList(m['data']).map(SgTicket.fromJson).toList();
    return SgPage(items, sgInt(m['total'], items.length), sgInt(m['max_pages'], 1));
  }

  Future<List<SgAttendance>> attendance() async =>
      sgList((await get('${ApiEndpoints.manageTickets}/summary'))['data']).map(SgAttendance.fromJson).toList();

  /// Checks a guest in from the text inside their QR (the signed scan URL).
  /// Never throws for a "bad ticket" — returns {ok, code, message, ticket}.
  Future<SgScanResult> scanTicket(String qr) async {
    final match = RegExp(r'ticket/scan/(\d+)/(\d+)').firstMatch(qr);
    final uri = Uri.tryParse(qr.trim());
    final code = uri?.queryParameters['code'];
    if (match == null || code == null || code.isEmpty) {
      return SgScanResult(false, 'invalid', tr('الكود ده مش تذكرة Sharm GO.'), null);
    }
    try {
      final res = await _dio.post(ApiEndpoints.scanTicket(match.group(1), match.group(2)), data: {'code': code});
      final m = sgMap(res.data);
      final t = sgMap(m['ticket']);
      return SgScanResult(m['status'] == 1 || m['status'] == true, sgStr(m['code']) ?? 'ok', sgStr(m['message']) ?? '',
          t.isEmpty ? null : SgTicket.fromJson(t));
    } on DioException catch (e) {
      final m = sgMap(e.response?.data);
      return SgScanResult(false, sgStr(m['code']) ?? 'error', sgStr(m['message']) ?? ServerFailure.fromDioException(e).message, null);
    }
  }

  Future<void> setWishlist(String type, int id, bool on) =>
      on ? post(ApiEndpoints.addToWishlist(type, id)) : delete(ApiEndpoints.removeFromWishlist(type, id));
}

final sgApiProvider = Provider<SgApi>((ref) => SgApi(ref.watch(sgDioProvider)));

/// Same Dio as the rest of the app, but without the offline mock interceptor:
/// Sharm GO screens must never show fabricated data.
final sgDioProvider = Provider<Dio>((ref) {
  final dio = ref.watch(dioProvider);
  final clone = Dio(dio.options)..httpClientAdapter = dio.httpClientAdapter;
  for (final i in dio.interceptors) {
    if (i.runtimeType.toString() == 'MockApiInterceptor') continue;
    clone.interceptors.add(i);
  }
  return clone;
});

// ---------------------------------------------------------------------------
// Providers
// ---------------------------------------------------------------------------

/// Query key for search providers: `type|k=v&k=v`.
class SgQuery {
  final String type;
  final Map<String, dynamic> params;
  final int limit;
  const SgQuery(this.type, [this.params = const {}, this.limit = 12]);

  @override
  bool operator ==(Object o) =>
      o is SgQuery && o.type == type && o.limit == limit && _enc(o.params) == _enc(params);
  @override
  int get hashCode => Object.hash(type, limit, _enc(params));
  static String _enc(Map<String, dynamic> m) {
    final keys = m.keys.toList()..sort();
    return keys.map((k) => '$k=${m[k]}').join('&');
  }
}

final sgSearchProvider = FutureProvider.autoDispose.family<SgPage<SgItem>, SgQuery>((ref, q) {
  return ref.watch(sgApiProvider).search(q.type, params: q.params, limit: q.limit);
});

final sgDetailProvider = FutureProvider.autoDispose.family<SgDetail, (String, int)>((ref, k) {
  return ref.watch(sgApiProvider).detail(k.$1, k.$2);
});

final sgGuidesProvider = FutureProvider.autoDispose.family<SgPage<SgGuide>, String>((ref, lang) {
  return ref.watch(sgApiProvider).guides(params: lang.isEmpty ? null : {'languages[]': lang});
});

final sgGuideDetailProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, id) {
  return ref.watch(sgApiProvider).guideDetail(id);
});

final sgLocationsProvider = FutureProvider<List<SgLocation>>((ref) => ref.watch(sgApiProvider).locations());

final sgIsAuthed = Provider<bool>((ref) => ref.watch(authProvider).isAuthenticated);

/// The unified trip cart. Empty when signed out.
final sgCartProvider = FutureProvider<SgCart>((ref) async {
  if (!ref.watch(sgIsAuthed)) return const SgCart();
  return ref.watch(sgApiProvider).cart();
});

final sgBookingsProvider = FutureProvider.autoDispose<List<SgBooking>>((ref) async {
  if (!ref.watch(sgIsAuthed)) return const [];
  return ref.watch(sgApiProvider).bookingHistory();
});

final sgWishlistProvider = FutureProvider.autoDispose<List<SgItem>>((ref) async {
  if (!ref.watch(sgIsAuthed)) return const [];
  return ref.watch(sgApiProvider).wishlist();
});

class SgScanResult {
  final bool ok;
  final String code, message;
  final SgTicket? ticket;
  const SgScanResult(this.ok, this.code, this.message, this.ticket);
}

/// The signed-in user as `/auth/me` returns it (null when signed out).
final sgMeProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  if (!ref.watch(sgIsAuthed)) return null;
  return ref.watch(sgApiProvider).me();
});

final sgStoresProvider = FutureProvider.autoDispose<List<SgStore>>((ref) => ref.watch(sgApiProvider).stores());

final sgOrderTicketsProvider = FutureProvider.autoDispose.family<List<SgTicket>, String>((ref, orderCode) {
  return ref.watch(sgApiProvider).tickets(orderCode: orderCode);
});

final sgBookingTicketsProvider = FutureProvider.autoDispose.family<List<SgTicket>, int>((ref, bookingId) {
  return ref.watch(sgApiProvider).tickets(bookingId: bookingId);
});

final sgAttendanceProvider = FutureProvider.autoDispose<List<SgAttendance>>((ref) => ref.watch(sgApiProvider).attendance());

final sgGatewaysProvider = FutureProvider.autoDispose<List<SgGateway>>((ref) => ref.watch(sgApiProvider).gateways());

/// Enabled modules from `/configs` → booking_types keys (tile shows only if enabled).
final sgModulesProvider = FutureProvider<Set<String>>((ref) async {
  try {
    final m = await ref.watch(sgApiProvider).get(ApiEndpoints.configs);
    final bt = m['booking_types'] ?? sgMap(m['data'])['booking_types'];
    final keys = sgMap(bt).keys.toSet();
    return keys.isEmpty ? sgTypeNames.keys.toSet() : {...keys, 'guide'};
  } catch (_) {
    return sgTypeNames.keys.toSet();
  }
});
