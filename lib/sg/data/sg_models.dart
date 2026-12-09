import 'package:intl/intl.dart';

import '../i18n/sg_i18n.dart';
import 'sg_prefs.dart' show SgFmt;

// Small helpers for the loosely-typed Booking Core API.
num? sgNum(dynamic v) {
  if (v == null) return null;
  if (v is num) return v;
  return num.tryParse(v.toString().replaceAll(RegExp(r'[^0-9.\-]'), ''));
}

int sgInt(dynamic v, [int fallback = 0]) => sgNum(v)?.toInt() ?? fallback;

String? sgStr(dynamic v) {
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty || s == 'null' ? null : s;
}

bool sgBool(dynamic v) => v == true || v == 1 || v == '1' || v == 'true';

Map<String, dynamic> sgMap(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<Map<String, dynamic>> sgList(dynamic v) {
  if (v is List) return v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  if (v is Map) return v.values.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  return const [];
}

/// Strip HTML tags/entities from API rich text.
String sgPlain(String? html) {
  if (html == null) return '';
  return html
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#039;', "'")
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

/// Formats an API price (always the site's main currency, USD) in the user's display currency.
String sgMoney(num? v, {bool free = true}) {
  if (v == null) return '—';
  if (v == 0 && free) return tr('مجاناً');
  final c = SgFmt.currency;
  final x = v * c.rate;
  final f = NumberFormat.decimalPattern('en');
  f.maximumFractionDigits = c.isMain && x % 1 != 0 ? 2 : c.decimals;
  final n = f.format(c.isMain ? x : x.roundToDouble());
  // LTR isolate (U+2066…U+2069) so "3,000 E£" isn't reordered inside Arabic text.
  return '\u2066${c.symbolLeft ? '${c.symbol}$n' : '$n ${c.symbol}'}\u2069';
}

/// The same amount in USD — what the payment gateway actually charges.
String sgUsd(num? v) {
  if (v == null) return '—';
  final f = NumberFormat.decimalPattern('en')..maximumFractionDigits = v % 1 == 0 ? 0 : 2;
  return 'USD ${f.format(v)}';
}

String sgDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String sgDateLabel(DateTime d) => _latinDigits(DateFormat('EEEE d MMMM', SgFmt.lang).format(d));
String sgDateShort(DateTime d) => _latinDigits(DateFormat('d MMM', SgFmt.lang).format(d));

/// The 'ar' locale formats with ٠-٩; the rest of the UI (prices, times) uses 0-9.
String _latinDigits(String s) => s.replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x0660}');

Map<String, String> get sgTypeNames => {
  'tour': tr('رحلات'),
  'hotel': tr('فنادق'),
  'space': tr('شقق فندقية'),
  'boat': tr('مراكب'),
  'flight': tr('طيران'),
  'car': tr('سيارات'),
  'event': tr('فعاليات'),
  'museum': tr('المتاحف والمعالم'),
  'visa': tr('التأشيرات'),
  'product': tr('متجر الهدايا'),
  'guide': tr('مرشدين'),
};

Map<String, String> get sgTypeSingular => {
  'tour': tr('رحلة'),
  'hotel': tr('فندق'),
  'space': tr('شقة فندقية'),
  'boat': tr('مركب'),
  'flight': tr('طيران'),
  'car': tr('ترانسفير / سيارة'),
  'event': tr('فعالية'),
  'museum': tr('متحف'),
  'visa': tr('تأشيرة'),
  'product': tr('منتج'),
};

/// A search/list item from `/{type}/search` (also `related[]`, wishlist rows).
class SgItem {
  final int id;
  final String type;
  final String title;
  final num? price;
  final num? salePrice;
  final int? discountPercent;
  final String? image;
  final String content;
  final int? locationId;
  final String? locationName;
  final bool featured;
  bool wishlisted;
  final num reviewScore;
  final int reviewCount;
  final Map<String, dynamic> raw;

  SgItem({
    required this.id,
    required this.type,
    required this.title,
    this.price,
    this.salePrice,
    this.discountPercent,
    this.image,
    this.content = '',
    this.locationId,
    this.locationName,
    this.featured = false,
    this.wishlisted = false,
    this.reviewScore = 0,
    this.reviewCount = 0,
    this.raw = const {},
  });

  /// The price the customer pays.
  num? get finalPrice {
    final s = salePrice;
    if (s != null && s > 0 && price != null && s < price!) return s;
    return price;
  }

  bool get hasDiscount => salePrice != null && salePrice! > 0 && price != null && salePrice! < price!;

  String? str(String k) => sgStr(raw[k]);

  factory SgItem.fromJson(Map<String, dynamic> j, [String? fallbackType]) {
    final loc = sgMap(j['location']);
    final rs = sgMap(j['review_score']);
    return SgItem(
      id: sgInt(j['id']),
      type: sgStr(j['object_model']) ?? fallbackType ?? 'tour',
      title: sgStr(j['title']) ?? sgStr(j['name']) ?? '',
      price: sgNum(j['price']),
      salePrice: sgNum(j['sale_price']),
      discountPercent: sgNum(j['discount_percent'])?.toInt(),
      image: sgStr(j['image']) ?? sgStr(j['image_url']),
      content: sgPlain(sgStr(j['content'])),
      locationId: sgNum(loc['id'])?.toInt(),
      locationName: sgStr(loc['name']),
      featured: sgBool(j['is_featured']),
      wishlisted: sgBool(j['is_wishlist']),
      reviewScore: sgNum(rs['score_total']) ?? 0,
      reviewCount: sgInt(rs['total_review']),
      raw: j,
    );
  }
}

class SgPage<T> {
  final List<T> items;
  final int total;
  final int totalPages;
  const SgPage(this.items, this.total, this.totalPages);
}

/// Full detail payload (`/{type}/detail/{id}` → data). Typed accessors for the shared fields.
class SgDetail {
  final Map<String, dynamic> j;
  final String type;
  SgDetail(this.j, this.type);

  int get id => sgInt(j['id']);
  String get title => sgStr(j['title']) ?? '';
  num? get price => sgNum(j['price']);
  num? get salePrice => sgNum(j['sale_price']);
  num? get finalPrice {
    final s = salePrice;
    if (s != null && s > 0 && price != null && s < price!) return s;
    return price;
  }

  String? get image => sgStr(j['banner_image']) ?? sgStr(j['image']);
  List<String> get gallery {
    final g = j['gallery'];
    if (g is! List) return [if (image != null) image!];
    return g
        .map((e) => e is Map ? (sgStr(e['large']) ?? sgStr(e['thumb'])) : sgStr(e))
        .whereType<String>()
        .toList();
  }

  String get content => sgPlain(sgStr(j['content']));
  String? get address => sgStr(j['address']);
  String? get locationName => sgStr(sgMap(j['location'])['name']);
  double? get lat => sgNum(j['map_lat'])?.toDouble();
  double? get lng => sgNum(j['map_lng'])?.toDouble();
  bool get wishlisted => sgBool(j['is_wishlist']);
  num get reviewScore => sgNum(sgMap(j['review_score'])['score_total']) ?? 0;
  int get reviewCount => sgInt(sgMap(j['review_score'])['total_review']);
  String? get reviewText => sgStr(sgMap(j['review_score'])['score_text']);
  List<Map<String, dynamic>> get reviews => sgList(sgMap(j['review_lists'])['data']);
  List<Map<String, dynamic>> get faqs => sgList(j['faqs']);
  List<String> get include => sgList(j['include']).map((e) => sgStr(e['title'])).whereType<String>().toList();
  List<String> get exclude => sgList(j['exclude']).map((e) => sgStr(e['title'])).whereType<String>().toList();
  List<Map<String, dynamic>> get itinerary => sgList(j['itinerary']);
  List<Map<String, dynamic>> get policy => sgList(j['policy']);
  List<Map<String, dynamic>> get personTypes => sgList(j['person_types']);
  List<Map<String, dynamic>> get ticketTypes => sgList(j['ticket_types']);
  List<Map<String, dynamic>> get extraPrices => sgBool(j['enable_extra_price']) ? sgList(j['extra_price']) : const [];
  List<SgItem> get related => sgList(j['related']).map((e) => SgItem.fromJson(e, type)).toList();
  String? get category => sgStr(sgMap(j['category'])['name']);
  String? get duration => sgStr(j['duration']);
  String? get startTime => sgStr(j['start_time']);
  String? s(String k) => sgStr(j[k]);
  num? n(String k) => sgNum(j[k]);

  /// Term groups → list of (group title, [term titles]).
  List<MapEntry<String, List<String>>> get terms {
    final t = j['terms'];
    final out = <MapEntry<String, List<String>>>[];
    for (final g in sgList(t)) {
      final parent = sgMap(g['parent']);
      final children = sgList(g['child']).map((c) => sgStr(c['title'])).whereType<String>().toList();
      final title = sgStr(parent['title']);
      if (title != null && children.isNotEmpty) out.add(MapEntry(title, children));
    }
    return out;
  }
}

class SgGuide {
  final int id;
  final String? uuid;
  final String name;
  final String? avatar;
  final String? city;
  final String? guideType;
  final String? tourType;
  final bool available;
  final bool freeConsultation;
  final num? pricePerHour;
  final String? displayPrice;
  final List<String> languages;
  final int museumsCount;
  final Map<String, dynamic> raw;

  SgGuide({
    required this.id,
    this.uuid,
    required this.name,
    this.avatar,
    this.city,
    this.guideType,
    this.tourType,
    this.available = true,
    this.freeConsultation = false,
    this.pricePerHour,
    this.displayPrice,
    this.languages = const [],
    this.museumsCount = 0,
    this.raw = const {},
  });

  factory SgGuide.fromJson(Map<String, dynamic> j) => SgGuide(
        id: sgInt(j['id']),
        uuid: sgStr(j['uuid']),
        name: sgStr(j['name']) ?? sgStr(j['display_name']) ?? '',
        avatar: sgStr(j['avatar_url']) ?? sgStr(j['avatar']),
        city: sgStr(j['city']),
        guideType: sgStr(j['guide_type']),
        tourType: sgStr(j['tour_type']),
        available: j['is_available'] == null ? true : sgBool(j['is_available']),
        freeConsultation: sgBool(j['free_consultation']),
        pricePerHour: sgNum(j['price_per_hour']),
        displayPrice: sgStr(j['display_price_per_hour']),
        languages: (j['languages'] is List) ? (j['languages'] as List).map((e) => e is Map ? (sgStr(e['code']) ?? sgStr(e['name']) ?? '') : e.toString()).where((e) => e.isNotEmpty).toList() : const [],
        museumsCount: sgInt(j['museums_count']),
        raw: j,
      );

  String get languagesLabel => languages.map(sgLangLabel).join(' · ');
}

String sgLangLabel(String code) {
  switch (code.toLowerCase()) {
    case 'ar':
      return tr('عربي');
    case 'en':
      return 'EN';
    case 'ru':
      return 'RU';
    case 'it':
      return 'IT';
    case 'de':
      return 'DE';
    case 'fr':
      return 'FR';
    case 'es':
      return 'ES';
    case 'zh':
      return '中文';
    case 'pl':
      return 'PL';
    case 'uk':
      return 'UA';
    default:
      return code.toUpperCase();
  }
}

class SgLocation {
  final int id;
  final String title;
  final String? image;
  final String content;
  SgLocation(this.id, this.title, this.image, this.content);
  factory SgLocation.fromJson(Map<String, dynamic> j) =>
      SgLocation(sgInt(j['id']), sgStr(j['title']) ?? sgStr(j['name']) ?? '', sgStr(j['image']), sgPlain(sgStr(j['content'])));
}

/// Draft booking inside the unified cart (`GET /cart` → items[]).
class SgCartItem {
  final int id;
  final String code;
  final String type;
  final int objectId;
  final num total;
  final int guests;
  final DateTime? start;
  final DateTime? end;
  final Map<String, dynamic> meta;
  final SgItem? service;

  SgCartItem({
    required this.id,
    required this.code,
    required this.type,
    required this.objectId,
    required this.total,
    required this.guests,
    this.start,
    this.end,
    this.meta = const {},
    this.service,
  });

  factory SgCartItem.fromJson(Map<String, dynamic> j) {
    final svc = sgMap(j['service']);
    final type = sgStr(j['object_model']) ?? 'tour';
    return SgCartItem(
      id: sgInt(j['id']),
      code: sgStr(j['code']) ?? '',
      type: type,
      objectId: sgInt(j['object_id']),
      total: sgNum(j['total']) ?? 0,
      guests: sgInt(j['total_guests']),
      start: DateTime.tryParse(sgStr(j['start_date']) ?? ''),
      end: DateTime.tryParse(sgStr(j['end_date']) ?? ''),
      meta: sgMap(j['meta']),
      service: svc.isEmpty ? null : SgItem.fromJson(svc, type),
    );
  }

  int get qty => sgInt(meta['qty'], 1);
}

class SgCart {
  final List<SgCartItem> items;
  final num subtotal;
  final num discount;
  final num total;
  final String? couponCode;
  final String? couponMessage;
  final bool needsAddress;
  const SgCart({
    this.items = const [],
    this.subtotal = 0,
    this.discount = 0,
    this.total = 0,
    this.couponCode,
    this.couponMessage,
    this.needsAddress = false,
  });

  factory SgCart.fromJson(Map<String, dynamic> j) => SgCart(
        items: sgList(j['items']).map(SgCartItem.fromJson).toList(),
        subtotal: sgNum(j['subtotal']) ?? 0,
        discount: sgNum(j['discount']) ?? 0,
        total: sgNum(j['total']) ?? 0,
        couponCode: sgStr(j['coupon_code']),
        couponMessage: sgStr(j['coupon_message']),
        needsAddress: sgBool(j['needs_address']),
      );

  int get count => items.length;
}

class SgGateway {
  final String key;
  final String name;
  final String? logo;
  final bool offline;
  final bool supportsCart;
  SgGateway(this.key, this.name, this.logo, this.offline, this.supportsCart);
}

/// A booking row from `/user/booking-history`.
class SgBooking {
  final int id;
  final String code;
  final String type;
  final int objectId;
  final String title;
  final String status;
  final num total;
  final num paid;
  final int guests;
  final DateTime? start;
  final DateTime? end;
  final Map<String, dynamic> meta;
  final Map<String, dynamic> raw;

  SgBooking({
    required this.id,
    required this.code,
    required this.type,
    required this.objectId,
    required this.title,
    required this.status,
    required this.total,
    required this.paid,
    required this.guests,
    this.start,
    this.end,
    this.meta = const {},
    this.raw = const {},
  });

  factory SgBooking.fromJson(Map<String, dynamic> j) => SgBooking(
        id: sgInt(j['id']),
        code: sgStr(j['code']) ?? '',
        type: sgStr(j['object_model']) ?? 'tour',
        objectId: sgInt(j['object_id']),
        title: sgStr(sgMap(j['service'])['title']) ?? '',
        status: sgStr(j['status']) ?? '',
        total: sgNum(j['total']) ?? 0,
        paid: sgNum(j['paid']) ?? 0,
        guests: sgInt(j['total_guests']),
        start: DateTime.tryParse(sgStr(j['start_date']) ?? ''),
        end: DateTime.tryParse(sgStr(j['end_date']) ?? ''),
        meta: sgMap(j['booking_meta']),
        raw: j,
      );

  bool get isCancelled => const ['cancelled', 'failed', 'unpaid'].contains(status);
  bool get isDone => status == 'completed' || (start != null && (end ?? start!).isBefore(DateTime.now().subtract(const Duration(days: 1))) && !isCancelled);

  String get statusLabel {
    switch (status) {
      case 'paid':
        return tr('مدفوع');
      case 'completed':
        return tr('تمت');
      case 'confirmed':
        return tr('مؤكد');
      case 'processing':
        return tr('قيد التنفيذ');
      case 'partial_payment':
        return tr('مدفوع جزئياً');
      case 'unpaid':
        return tr('غير مدفوع');
      case 'cancelled':
        return tr('ملغي');
      case 'failed':
        return tr('فشل');
      case 'draft':
        return tr('في السلة');
      default:
        return tr('في الانتظار');
    }
  }
}

/// A shop store = a vendor with published products (`/product/stores`).
class SgStore {
  final int id;
  final String name;
  final String? avatar, bio, city;
  final int total;
  final num minPrice;
  final List<String> images;
  final List<(int, String)> categories;

  const SgStore({
    required this.id,
    required this.name,
    this.avatar,
    this.bio,
    this.city,
    this.total = 0,
    this.minPrice = 0,
    this.images = const [],
    this.categories = const [],
  });

  factory SgStore.fromJson(Map<String, dynamic> j) => SgStore(
        id: sgInt(j['id']),
        name: sgStr(j['name']) ?? '',
        avatar: sgStr(j['avatar']),
        bio: sgStr(j['bio']),
        city: sgStr(j['city']),
        total: sgInt(j['total']),
        minPrice: sgNum(j['min_price']) ?? 0,
        images: (j['images'] is List ? j['images'] as List : const []).map((e) => '$e').toList(),
        categories: sgList(j['categories']).map((c) => (sgInt(c['id']), sgStr(c['name']) ?? '')).toList(),
      );
}

/// One person's ticket (a booking passenger) — see TicketPayload on the server.
class SgTicket {
  final int id;
  final String name;
  final String? ticketType, seatType;
  final bool scanned;
  final DateTime? scannedAt;
  final String? qrData;
  final String? customer, phone;
  final Map<String, dynamic> booking;

  const SgTicket({
    required this.id,
    required this.name,
    this.ticketType,
    this.seatType,
    this.scanned = false,
    this.scannedAt,
    this.qrData,
    this.customer,
    this.phone,
    this.booking = const {},
  });

  String get title => sgStr(booking['title']) ?? '';
  String get code => sgStr(booking['code']) ?? '';
  String get type => sgStr(booking['object_model']) ?? '';
  DateTime? get start => DateTime.tryParse(sgStr(booking['start_date']) ?? '');
  String get label => [ticketType, seatType].whereType<String>().where((s) => s.isNotEmpty).join(' · ');

  factory SgTicket.fromJson(Map<String, dynamic> j) => SgTicket(
        id: sgInt(j['id']),
        name: sgStr(j['name']) ?? '',
        ticketType: sgStr(j['ticket_type']),
        seatType: sgStr(j['seat_type']),
        scanned: sgBool(j['is_scanned']),
        scannedAt: DateTime.tryParse(sgStr(j['scanned_at']) ?? ''),
        qrData: sgStr(j['qr_data']),
        customer: sgStr(j['customer']),
        phone: sgStr(j['phone']),
        booking: sgMap(j['booking']),
      );
}

/// Attendance for one service on one day (`/user/booking/ticket/summary`).
class SgAttendance {
  final String type, title;
  final int objectId, total, scanned;
  final String? image;
  final DateTime? date;
  const SgAttendance(this.type, this.objectId, this.title, this.image, this.date, this.total, this.scanned);

  factory SgAttendance.fromJson(Map<String, dynamic> j) => SgAttendance(
        sgStr(j['object_model']) ?? '',
        sgInt(j['object_id']),
        sgStr(j['title']) ?? '',
        sgStr(j['image']),
        DateTime.tryParse(sgStr(j['date']) ?? ''),
        sgInt(j['total']),
        sgInt(j['scanned']),
      );
}
