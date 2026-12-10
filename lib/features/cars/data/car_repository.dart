import 'dart:developer';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_response_handler.dart';
import '../../../../core/utils/html_utils.dart';

class CarFeatureItem {
  final int id;
  final String title;
  final String? iconUrl;

  const CarFeatureItem({required this.id, required this.title, this.iconUrl});

  factory CarFeatureItem.fromJson(Map<String, dynamic> json) {
    return CarFeatureItem(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      title: json['title']?.toString() ?? '',
      iconUrl: json['image_id']?.toString() ?? json['icon']?.toString(),
    );
  }
}

class CarExtraPrice {
  final int index;
  final String name;
  final double price;
  final String type; // e.g. 'one_time' or 'per_day'

  const CarExtraPrice({
    required this.index,
    required this.name,
    required this.price,
    this.type = 'one_time',
  });

  factory CarExtraPrice.fromJson(int index, Map<String, dynamic> json) {
    return CarExtraPrice(
      index: index,
      name: json['name']?.toString() ?? '',
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      type: json['type']?.toString() ?? 'one_time',
    );
  }
}

class CarBookingFee {
  final String name;
  final String? nameAr;
  final String? desc;
  final String? descAr;
  final double price;
  final String unit; // 'fixed' or 'percent'
  final String type; // 'one_time' or 'per_day'

  const CarBookingFee({
    required this.name,
    this.nameAr,
    this.desc,
    this.descAr,
    required this.price,
    this.unit = 'fixed',
    this.type = 'one_time',
  });

  String displayName(bool isAr) {
    if (isAr) {
      if (nameAr != null && nameAr!.isNotEmpty) return nameAr!;
      final lower = name.toLowerCase();
      if (lower.contains('equipment')) return 'رسوم المعدات';
      if (lower.contains('facility')) return 'رسوم المرفق';
      if (lower.contains('service')) return 'رسوم الخدمة';
      if (lower.contains('cleaning')) return 'رسوم التنظيف';
    }
    return name;
  }

  String displayDesc(bool isAr) {
    if (isAr) {
      if (descAr != null && descAr!.isNotEmpty) return descAr!;
      final lower = name.toLowerCase();
      if (lower.contains('equipment')) {
        return 'رسوم تدفع لمرة واحدة لتغطية تكاليف تجهيز ونظافة السيارة.';
      }
      if (lower.contains('facility')) {
        return 'تساعد في تشغيل المنصة وتقديم خدمات الدعم الفني على مدار الساعة طوال رحلتك.';
      }
    }
    return desc ?? '';
  }

  factory CarBookingFee.fromJson(Map<String, dynamic> json) {
    return CarBookingFee(
      name: json['name']?.toString() ?? '',
      nameAr: json['name_ar']?.toString(),
      desc: json['desc']?.toString(),
      descAr: json['desc_ar']?.toString(),
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      unit: json['unit']?.toString() ?? 'fixed',
      type: json['type']?.toString() ?? 'one_time',
    );
  }
}

class CarModel {
  final String id;
  final String title;
  final String category;
  final double price;
  final double? salePrice;
  final String pricePerDay;
  final int passengerCount;
  final int doors;
  final int baggage;
  final String transmission;
  final String imageUrl;
  final List<String> gallery;
  final String? locationName;
  final double rating;
  final int reviewsCount;
  final String description;
  final List<CarFeatureItem> features;
  final bool enableExtraPrice;
  final List<CarExtraPrice> extraPrices;
  final List<CarBookingFee> bookingFees;
  final int availableNumber;
  final List<Map<String, dynamic>> tripRoutes;

  const CarModel({
    required this.id,
    required this.title,
    required this.category,
    required this.price,
    this.salePrice,
    required this.pricePerDay,
    required this.passengerCount,
    this.doors = 4,
    this.baggage = 3,
    required this.transmission,
    required this.imageUrl,
    this.gallery = const [],
    this.locationName,
    this.rating = 4.8,
    this.reviewsCount = 12,
    this.description = '',
    this.features = const [],
    this.enableExtraPrice = false,
    this.extraPrices = const [],
    this.bookingFees = const [],
    this.availableNumber = 1,
    this.tripRoutes = const [],
  });

  factory CarModel.fromJson(Map<String, dynamic> json) {
    final rawPrice =
        double.tryParse(json['price']?.toString() ?? '300') ?? 300.0;
    final rawSalePrice = json['sale_price'] != null && json['sale_price'] != 0
        ? double.tryParse(json['sale_price'].toString())
        : null;

    final effectivePrice =
        (rawSalePrice != null && rawSalePrice > 0) ? rawSalePrice : rawPrice;

    double parsedRating = 4.8;
    int parsedReviews = 12;
    if (json['review_score'] is Map) {
      parsedRating = double.tryParse(
              json['review_score']['score_total']?.toString() ?? '4.8') ??
          4.8;
      parsedReviews = int.tryParse(
              json['review_score']['total_review']?.toString() ?? '12') ??
          12;
      if (parsedRating == 0) parsedRating = 4.8;
    }

    String img =
        json['image_url']?.toString() ?? json['image']?.toString() ?? '';
    if (img.isEmpty || img.contains('127.0.0.1')) {
      img =
          'https://images.unsplash.com/photo-1549399542-7e3f8b79c341?w=800&q=80';
    }

    List<String> gal = [];
    if (json['gallery'] is List) {
      gal = (json['gallery'] as List)
          .map((e) => e is Map
              ? (e['large']?.toString() ?? e['thumb']?.toString())
              : e.toString())
          .whereType<String>()
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (gal.isEmpty && img.isNotEmpty) {
      gal = [img];
    }

    List<CarFeatureItem> featList = [];
    if (json['terms'] is Map) {
      final terms = json['terms'] as Map<String, dynamic>;
      for (final val in terms.values) {
        if (val is Map && val['child'] is List) {
          for (final item in (val['child'] as List)) {
            if (item is Map<String, dynamic>) {
              featList.add(CarFeatureItem.fromJson(item));
            }
          }
        }
      }
    }

    String loc = 'الرياض';
    if (json['location'] is Map) {
      loc = json['location']['name']?.toString() ?? 'الرياض';
    } else if (json['location'] != null &&
        json['location'].toString().isNotEmpty) {
      loc = json['location'].toString();
    }

    final rawDesc =
        json['content']?.toString() ?? json['desc']?.toString() ?? '';
    final cleanDesc = HtmlUtils.stripHtml(rawDesc);

    final bool enableExtra = json['enable_extra_price'] == 1 ||
        json['enable_extra_price'] == true ||
        json['enable_extra_price']?.toString() == '1';

    List<CarExtraPrice> extras = [];
    if (json['extra_price'] is List) {
      final list = json['extra_price'] as List;
      for (int i = 0; i < list.length; i++) {
        final item = list[i];
        if (item is Map) {
          extras.add(CarExtraPrice.fromJson(i, item.cast<String, dynamic>()));
        }
      }
    } else if (json['extra_price'] is Map) {
      final map = json['extra_price'] as Map;
      int fallbackIndex = 0;
      map.forEach((key, val) {
        if (val is Map) {
          final parsedIndex = int.tryParse(key.toString()) ?? fallbackIndex;
          extras.add(CarExtraPrice.fromJson(
              parsedIndex, val.cast<String, dynamic>()));
        }
        fallbackIndex++;
      });
    }

    List<CarBookingFee> fees = [];
    if (json['booking_fee'] is List) {
      final list = json['booking_fee'] as List;
      for (final item in list) {
        if (item is Map) {
          fees.add(CarBookingFee.fromJson(item.cast<String, dynamic>()));
        }
      }
    } else if (json['booking_fee'] is Map) {
      final map = json['booking_fee'] as Map;
      for (final item in map.values) {
        if (item is Map) {
          fees.add(CarBookingFee.fromJson(item.cast<String, dynamic>()));
        }
      }
    }

    List<Map<String, dynamic>> routes = [];
    if (json['trip_routes'] is List) {
      for (final item in (json['trip_routes'] as List)) {
        if (item is Map) {
          routes.add(item.cast<String, dynamic>());
        }
      }
    } else if (json['trip_routes'] is Map) {
      final map = json['trip_routes'] as Map;
      for (final item in map.values) {
        if (item is Map) {
          routes.add(item.cast<String, dynamic>());
        }
      }
    }

    final int availNum = int.tryParse(json['number']?.toString() ?? '1') ?? 1;

    return CarModel(
      id: json['id']?.toString() ?? '0',
      title: json['title']?.toString() ??
          json['name']?.toString() ??
          'سيارة فاخرة',
      category: json['category'] is Map
          ? json['category']['name']?.toString() ?? 'فاخرة'
          : (json['category']?.toString() ?? 'فاخرة'),
      price: rawPrice,
      salePrice: rawSalePrice,
      pricePerDay: '${effectivePrice.toStringAsFixed(0)} ﷼ / يوم',
      passengerCount: int.tryParse(json['passenger']?.toString() ?? '5') ?? 5,
      doors: int.tryParse(json['door']?.toString() ?? '4') ?? 4,
      baggage: int.tryParse(json['baggage']?.toString() ?? '3') ?? 3,
      transmission: json['gear']?.toString() == 'Auto'
          ? 'أوتوماتيك'
          : (json['gear']?.toString() ?? 'أوتوماتيك'),
      imageUrl: img,
      gallery: gal,
      locationName: loc,
      rating: parsedRating,
      reviewsCount: parsedReviews,
      description: cleanDesc.isNotEmpty
          ? cleanDesc
          : 'سيارة حديثة ومريحة مجهزة بأعلى معايير السلامة والرفاهية لتنقلاتك داخل المملكة.',
      features: featList,
      enableExtraPrice: enableExtra,
      extraPrices: extras,
      bookingFees: fees,
      availableNumber: availNum,
      tripRoutes: routes,
    );
  }
}

abstract class CarRepository {
  Future<List<CarModel>> searchCars({String? search, int page = 1});
  Future<CarModel> getCarDetail(dynamic id);
}

class CarRepositoryImpl implements CarRepository {
  final Dio _dio;

  CarRepositoryImpl(this._dio);

  @override
  Future<List<CarModel>> searchCars({String? search, int page = 1}) async {
    try {
      final response = await _dio.get(
        ApiEndpoints.carSearch,
        queryParameters: {
          if (search != null && search.isNotEmpty) 's': search,
          'page': page,
          'limit': 10,
        },
      );
      final list = ApiResponseHandler.extractList(response.data);
      return list
          .map((e) => CarModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ServerFailure.fromDioException(e);
    }
  }

  @override
  Future<CarModel> getCarDetail(dynamic id) async {
    try {
      final response = await _dio.get(ApiEndpoints.carDetail(id));
      log('Car detail response: ${response.data}'); // Debug log
      final map = ApiResponseHandler.getDataOrThrow(
          response.data, 'لم يتم العثور على بيانات السيارة');
      return CarModel.fromJson(map as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ServerFailure.fromDioException(e);
    }
  }
}

final carRepositoryProvider = Provider<CarRepository>((ref) {
  return CarRepositoryImpl(ref.watch(dioProvider));
});

final carsListProvider = FutureProvider<List<CarModel>>((ref) async {
  return ref.watch(carRepositoryProvider).searchCars();
});

final carDetailProvider =
    FutureProvider.family<CarModel, dynamic>((ref, id) async {
  return ref.watch(carRepositoryProvider).getCarDetail(id);
});
