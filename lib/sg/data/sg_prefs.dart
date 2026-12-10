import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/network/api_endpoints.dart';
import 'sg_api.dart';
import 'sg_models.dart';

/// A display currency from the site's `/configs` → `currency` list.
/// Prices from the API are always in the main currency (USD); [rate] converts them.
class SgCurrency {
  final String code;
  final String symbol;
  final double rate;
  final bool symbolLeft;
  final int decimals;
  const SgCurrency(this.code, this.symbol, this.rate, {this.symbolLeft = true, this.decimals = 0});

  static const usd = SgCurrency('usd', r'$', 1);

  bool get isMain => code == 'usd';

  factory SgCurrency.fromJson(Map<String, dynamic> j) => SgCurrency(
        (sgStr(j['currency_main']) ?? 'usd').toLowerCase(),
        sgStr(j['symbol']) ?? '',
        sgNum(j['rate'])?.toDouble() ?? 1,
        symbolLeft: sgStr(j['currency_format']) != 'right',
        decimals: sgInt(j['currency_no_decimal']),
      );
}

/// Formatting state read by [sgMoney] and the date helpers. Set by the app root
/// on every build, so a change re-renders the whole tree.
class SgFmt {
  static SgCurrency currency = SgCurrency.usd;
  static String lang = 'ar';
}

final sgConfigsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final m = await ref.watch(sgApiProvider).get(ApiEndpoints.configs);
  return m;
});

final sgCurrenciesProvider = FutureProvider<List<SgCurrency>>((ref) async {
  try {
    final m = await ref.watch(sgConfigsProvider.future);
    final list = sgList(m['currency']).map((e) => SgCurrency.fromJson(sgMap(e))).where((c) => c.rate > 0).toList();
    return list.isEmpty ? const [SgCurrency.usd] : list;
  } catch (_) {
    return const [SgCurrency.usd];
  }
});

final sgCurrencyCodeProvider = StateNotifierProvider<SgCurrencyCodeNotifier, String>((ref) => SgCurrencyCodeNotifier());

class SgCurrencyCodeNotifier extends StateNotifier<String> {
  static const _key = 'sg_currency';
  SgCurrencyCodeNotifier() : super('usd') {
    SharedPreferences.getInstance().then((p) {
      final v = p.getString(_key);
      if (v != null && mounted) state = v;
    });
  }

  Future<void> set(String code) async {
    state = code;
    (await SharedPreferences.getInstance()).setString(_key, code);
  }
}

/// The selected currency, resolved against the site's list (falls back to USD).
final sgCurrencyProvider = Provider<SgCurrency>((ref) {
  final code = ref.watch(sgCurrencyCodeProvider);
  final list = ref.watch(sgCurrenciesProvider).value ?? const [SgCurrency.usd];
  return list.firstWhere((c) => c.code == code, orElse: () => SgCurrency.usd);
});
