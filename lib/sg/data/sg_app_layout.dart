import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../i18n/sg_i18n.dart';
import 'sg_api.dart';
import 'sg_models.dart';

/// One block of the home screen, chosen and ordered in the dashboard
/// (Mobile App › App home builder). See GET /api/app/home.
class SgSection {
  final String id, type;
  final String? _title, _titleEn, _subtitle, _subtitleEn, _cta, _ctaEn;
  final String? service, style, image, link;
  final int limit;
  final bool featured;
  final List<String> services;

  const SgSection(
    this.id,
    this.type, {
    String? title,
    String? titleEn,
    String? subtitle,
    String? subtitleEn,
    String? cta,
    String? ctaEn,
    this.service,
    this.style,
    this.image,
    this.link,
    this.limit = 8,
    this.featured = false,
    this.services = const [],
  })  : _title = title,
        _titleEn = titleEn,
        _subtitle = subtitle,
        _subtitleEn = subtitleEn,
        _cta = cta,
        _ctaEn = ctaEn;

  factory SgSection.fromJson(Map<String, dynamic> j) => SgSection(
        sgStr(j['id']) ?? '',
        sgStr(j['type']) ?? '',
        title: sgStr(j['title']),
        titleEn: sgStr(j['title_en']),
        subtitle: sgStr(j['subtitle']),
        subtitleEn: sgStr(j['subtitle_en']),
        cta: sgStr(j['cta']),
        ctaEn: sgStr(j['cta_en']),
        service: sgStr(j['service']),
        style: sgStr(j['style']),
        image: sgStr(j['image']),
        link: sgStr(j['link']),
        limit: sgInt(j['limit'], 8),
        featured: j['featured'] == true,
        services: [for (final s in (j['services'] is List ? j['services'] as List : const [])) '$s'],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'title': _title,
        'title_en': _titleEn,
        'subtitle': _subtitle,
        'subtitle_en': _subtitleEn,
        'cta': _cta,
        'cta_en': _ctaEn,
        'service': service,
        'style': style,
        'image': image,
        'link': link,
        'limit': limit,
        'featured': featured,
        'services': services,
      };

  static String? _pick(String? ar, String? en) {
    if (sgIsAr) return ar ?? (en == null ? null : tr(en));
    return en ?? (ar == null ? null : tr(ar));
  }

  /// Title in the app language, or [fallback] (Arabic, translated by [tr]).
  String title([String fallback = '']) => _pick(_title, _titleEn) ?? tr(fallback);
  String? get subtitle => _pick(_subtitle, _subtitleEn);
  String? get cta => _pick(_cta, _ctaEn);
}

/// What the app shows when the dashboard has no layout and the server
/// can't be reached. Same as the server defaults.
const sgDefaultSections = [
  SgSection('d1', 'hero', title: 'شرم كلها\nفي حجز واحد.', titleEn: 'All of Sharm\nin one booking.'),
  SgSection('d2', 'services'),
  SgSection('d3', 'shop_promo'),
  SgSection('d4', 'moods'),
  SgSection('d5', 'listing', title: 'رحلات مختارة لك', titleEn: 'Trips picked for you', service: 'tour', style: 'rail', limit: 8),
  SgSection('d6', 'cart_promo'),
  SgSection('d7', 'spotlight', service: 'event'),
  SgSection('d8', 'guides'),
  SgSection('d9', 'stays'),
];

const _layoutCacheKey = 'sg_home_layout_v1';

/// Home sections: from the server, else the last copy we saw, else defaults.
final sgHomeLayoutProvider = FutureProvider<List<SgSection>>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  try {
    final m = await ref.watch(sgApiProvider).get('/app/home');
    final list = sgList(m['sections']).map(SgSection.fromJson).where((s) => s.type.isNotEmpty).toList();
    await prefs.setString(_layoutCacheKey, jsonEncode([for (final s in list) s.toJson()]));
    return list;
  } catch (_) {
    final cached = prefs.getString(_layoutCacheKey);
    if (cached != null) {
      try {
        return sgList(jsonDecode(cached)).map(SgSection.fromJson).toList();
      } catch (_) {}
    }
    return sgDefaultSections;
  }
});

/// A full-screen ad from the dashboard (Mobile App › Full-screen ads).
class SgAd {
  final int id, rev, maxTimes, closeAfter;
  final String key, mediaType, url, frequency;
  final String? poster, link, _cta, _ctaEn;
  final List<String> placements;

  const SgAd({
    required this.id,
    required this.key,
    required this.rev,
    required this.mediaType,
    required this.url,
    required this.frequency,
    required this.placements,
    this.maxTimes = 1,
    this.closeAfter = 0,
    this.poster,
    this.link,
    String? cta,
    String? ctaEn,
  })  : _cta = cta,
        _ctaEn = ctaEn;

  factory SgAd.fromJson(Map<String, dynamic> j) => SgAd(
        id: sgInt(j['id']),
        key: sgStr(j['key']) ?? '${sgInt(j['id'])}',
        rev: sgInt(j['rev'], 1),
        mediaType: sgStr(j['media_type']) ?? 'image',
        url: sgStr(j['url']) ?? '',
        frequency: sgStr(j['frequency']) ?? 'once',
        placements: [for (final p in (j['placements'] is List ? j['placements'] as List : const [])) '$p'],
        maxTimes: sgInt(j['max_times'], 1),
        closeAfter: sgInt(j['close_after']),
        poster: sgStr(j['poster']),
        link: sgStr(j['link']),
        cta: sgStr(j['cta']),
        ctaEn: sgStr(j['cta_en']),
      );

  bool get isVideo => mediaType == 'video';
  String? get cta => sgIsAr ? (_cta ?? _ctaEn) : (_ctaEn ?? _cta);
}

final sgAdsProvider = FutureProvider<List<SgAd>>((ref) async {
  final m = await ref.watch(sgApiProvider).get('/app/ads');
  return sgList(m['data']).map(SgAd.fromJson).where((a) => a.url.isNotEmpty).toList();
});
