import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sg_api.dart';
import 'sg_models.dart';

/// A booking a guest put in the cart before signing in: the same body the
/// server's addToCart takes, kept on the device.
class SgGuestItem {
  final String key;
  final Map<String, dynamic> body;
  const SgGuestItem(this.key, this.body);

  String get type => sgStr(body['service_type']) ?? '';
  int get id => sgInt(body['service_id']);
  DateTime? get start => DateTime.tryParse(sgStr(body['start_date']) ?? '');
  DateTime? get end => DateTime.tryParse(sgStr(body['end_date']) ?? '');
  int get qty => sgInt(body['qty'], 1);

  /// People on the booking, whichever way the service counts them.
  int get guests {
    final g = sgInt(body['guests']) + sgInt(body['adults']) + sgInt(body['children']);
    if (g > 0) return g;
    final types = body['person_types'];
    if (types is List) return types.fold<int>(0, (a, t) => a + (t is Map ? sgInt(t['number']) : 0));
    return 0;
  }

  Map<String, dynamic> toJson() => {'key': key, 'body': body};
  static SgGuestItem? fromJson(dynamic j) =>
      j is Map && j['body'] is Map ? SgGuestItem('${j['key']}', Map<String, dynamic>.from(j['body'] as Map)) : null;
}

const _prefsKey = 'sg_guest_cart_v1';

/// The guest cart. Moved into the account cart right after sign-in ([sync]).
class SgGuestCart extends Notifier<List<SgGuestItem>> {
  bool syncing = false;
  late Future<void> _ready;

  @override
  List<SgGuestItem> build() {
    _ready = _load();
    return const [];
  }

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_prefsKey);
    if (raw == null) return;
    try {
      state = (jsonDecode(raw) as List).map(SgGuestItem.fromJson).whereType<SgGuestItem>().toList();
    } catch (_) {}
  }

  Future<void> _save() async =>
      (await SharedPreferences.getInstance()).setString(_prefsKey, jsonEncode([for (final i in state) i.toJson()]));

  Future<void> add(Map<String, dynamic> body) async {
    await _ready;
    // The same product again just adds to its quantity.
    if (sgStr(body['service_type']) == 'product') {
      final i = state.indexWhere((e) => e.type == 'product' && e.id == sgInt(body['service_id']));
      if (i >= 0) {
        final old = state[i];
        final merged = {...old.body, 'qty': old.qty + sgInt(body['qty'], 1)};
        state = [...state]..[i] = SgGuestItem(old.key, merged);
        return _save();
      }
    }
    state = [...state, SgGuestItem('${DateTime.now().microsecondsSinceEpoch}', Map<String, dynamic>.from(body))];
    await _save();
  }

  Future<void> remove(String key) async {
    await _ready;
    state = state.where((e) => e.key != key).toList();
    await _save();
  }

  /// Puts every guest item into the signed-in customer's cart. Items the
  /// server refuses (sold out, date passed…) are dropped and their errors returned.
  Future<List<String>> sync(SgApi api) async {
    await _ready;
    if (syncing || state.isEmpty) return const [];
    syncing = true;
    final errors = <String>[];
    try {
      for (final item in [...state]) {
        try {
          await api.addToCart(item.body);
        } on SgApiException catch (e) {
          errors.add(e.message);
        } catch (e) {
          // Network trouble: keep the item and try again next time.
          continue;
        }
        state = state.where((e) => e.key != item.key).toList();
        await _save();
      }
    } finally {
      syncing = false;
    }
    return errors;
  }
}

final sgGuestCartProvider = NotifierProvider<SgGuestCart, List<SgGuestItem>>(SgGuestCart.new);

/// Items shown on the cart badge: the account cart, or the guest cart.
final sgCartBadgeProvider = Provider<int>((ref) {
  if (ref.watch(sgIsAuthed)) return ref.watch(sgCartProvider).valueOrNull?.count ?? 0;
  return ref.watch(sgGuestCartProvider).length;
});
