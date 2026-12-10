import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'booking_repository.dart';

class PaymentGatewayItem {
  final String id;
  final String name;
  final String nameAr;
  final String desc;
  final String descAr;
  final bool isOffline;
  final bool supportsCart;
  final String? logo;
  final String iconType;

  const PaymentGatewayItem({
    required this.id,
    required this.name,
    required this.nameAr,
    required this.desc,
    required this.descAr,
    this.isOffline = false,
    this.supportsCart = false,
    this.logo,
    required this.iconType,
  });

  bool get isEdfaPay => id.toLowerCase().contains('edfa');
  bool get isMoyasar => id.startsWith('moyasar');

  factory PaymentGatewayItem.fromApi(String key, Map<String, dynamic> json) {
    final rawName = json['name']?.toString() ?? key;
    final isOff = json['is_offline'] == true || key.contains('offline');
    final suppCart = json['supports_cart'] == true;
    final logoUrl = json['logo']?.toString();

    String nameAr = rawName;
    String nameEn = rawName;
    String descAr = json['desc']?.toString() ?? '';
    String descEn = descAr;

    if (key.toLowerCase().contains('edfa')) {
      nameAr = 'الدفع بالبطاقة (مدى، فيزا، ماستركارد، Apple Pay)';
      nameEn = rawName.isNotEmpty
          ? rawName
          : 'Pay by card (Mada, Visa, Mastercard, Apple Pay)';
      descAr = descAr.isNotEmpty
          ? descAr
          : 'دفع آمن وفوري عبر بوابة إدفا باي (EdfaPay)';
      descEn = descEn.isNotEmpty ? descEn : 'Secure instant payment via EdfaPay';
    } else if (key.toLowerCase().contains('moya')) {
      nameAr = 'ميسر (Moyasar)';
      nameEn = rawName.isNotEmpty ? rawName : 'Moyasar';
      descAr = descAr.isNotEmpty
          ? descAr
          : 'دفع إلكتروني آمن عبر ميسر (Moyasar)';
      descEn = descEn.isNotEmpty ? descEn : 'Online payment via Moyasar';
    } else if (isOff) {
      nameAr = 'الدفع عند الوصول';
      nameEn = rawName.isNotEmpty ? rawName : 'Offline Payment';
      descAr = descAr.isNotEmpty
          ? descAr
          : 'ادفع نقدًا عند استلام الخدمة أو الوصول';
      descEn = descEn.isNotEmpty ? descEn : 'Pay in cash when service is delivered';
    }

    return PaymentGatewayItem(
      id: key,
      name: nameEn,
      nameAr: nameAr,
      desc: descEn,
      descAr: descAr,
      isOffline: isOff,
      supportsCart: suppCart,
      logo: logoUrl,
      iconType: isOff ? 'offline' : 'card',
    );
  }
}

const _edfaPayGateway = PaymentGatewayItem(
  id: 'edfapay',
  name: 'Pay by card (Mada, Visa, Mastercard, Apple Pay)',
  nameAr: 'الدفع الإلكتروني (مدى، فيزا، ماستركارد، Apple Pay)',
  desc: 'Secure payment via EdfaPay',
  descAr: 'دفع آمن ومشفر عبر بوابة EdfaPay (مدى، فيزا، ماستركارد، Apple Pay)',
  iconType: 'card',
  supportsCart: true,
  isOffline: false,
);

const _moyasarGateway = PaymentGatewayItem(
  id: 'moyasar',
  name: 'Moyasar',
  nameAr: 'ميسر (Moyasar)',
  desc: 'Online payment via Moyasar',
  descAr: 'دفع إلكتروني آمن عبر ميسر (Moyasar)',
  iconType: 'card',
  supportsCart: true,
  isOffline: false,
);

const appPaymentGateways = <PaymentGatewayItem>[
  _edfaPayGateway,
  _moyasarGateway,
];

enum PaymentGatewaysMode {
  both,
  edfaPayOnly,
  moyasarOnly,
  codOnly,
}

const defaultPaymentGatewaysMode = PaymentGatewaysMode.both;

class PaymentGatewaysManager extends StateNotifier<PaymentGatewaysMode> {
  PaymentGatewaysManager(
      {PaymentGatewaysMode initialMode = defaultPaymentGatewaysMode})
      : super(initialMode);

  Set<String>? _allowedIds;
  List<PaymentGatewayItem> _serverGateways = appPaymentGateways;

  void updateServerGateways(List<PaymentGatewayItem> gateways) {
    if (gateways.isNotEmpty) {
      _serverGateways = gateways;
    }
  }

  void setMode(PaymentGatewaysMode mode) {
    _allowedIds = null;
    state = mode;
  }

  void showBoth() => setMode(PaymentGatewaysMode.both);

  void showEdfaPayOnly() => setMode(PaymentGatewaysMode.edfaPayOnly);

  void showMoyasarOnly() => setMode(PaymentGatewaysMode.moyasarOnly);

  void showCodOnly() => setMode(PaymentGatewaysMode.codOnly);

  void showOnly(Set<String> gatewayIds) {
    _allowedIds = gatewayIds;
    state = PaymentGatewaysMode.both;
  }

  void resetToDefault() => setMode(defaultPaymentGatewaysMode);

  List<PaymentGatewayItem> get visibleGateways {
    final basePool =
        _serverGateways.isNotEmpty ? _serverGateways : appPaymentGateways;
    final pool = _allowedIds == null
        ? basePool
        : basePool.where((g) => _allowedIds!.contains(g.id)).toList();
    return switch (state) {
      PaymentGatewaysMode.both => pool,
      PaymentGatewaysMode.edfaPayOnly =>
        pool.where((g) => g.isEdfaPay).toList(),
      PaymentGatewaysMode.moyasarOnly =>
        pool.where((g) => g.isMoyasar).toList(),
      PaymentGatewaysMode.codOnly => pool.where((g) => g.isOffline).toList(),
    };
  }
}

final paymentGatewaysManagerProvider =
    StateNotifierProvider<PaymentGatewaysManager, PaymentGatewaysMode>(
  (ref) => PaymentGatewaysManager(),
);

final paymentGatewaysProvider =
    FutureProvider<List<PaymentGatewayItem>>((ref) async {
  try {
    final repo = ref.read(bookingRepositoryProvider);
    final res = await repo.getPaymentGateways();
    if (res.isNotEmpty) {
      final list = <PaymentGatewayItem>[];
      res.forEach((key, value) {
        if (key == 'status' || key == 'message') return;
        if (value is Map) {
          list.add(PaymentGatewayItem.fromApi(
              key, value.cast<String, dynamic>()));
        }
      });
      if (list.isNotEmpty) {
        list.sort((a, b) {
          if (a.isEdfaPay) return -1;
          if (b.isEdfaPay) return 1;
          if (!a.isOffline && b.isOffline) return -1;
          if (a.isOffline && !b.isOffline) return 1;
          return 0;
        });
        ref
            .read(paymentGatewaysManagerProvider.notifier)
            .updateServerGateways(list);
        return list;
      }
    }
  } catch (e) {
    debugPrint('Payment gateways fetch fallback: $e');
  }
  return appPaymentGateways;
});

final visiblePaymentGatewaysProvider =
    Provider<List<PaymentGatewayItem>>((ref) {
  final asyncGateways = ref.watch(paymentGatewaysProvider);
  return asyncGateways.maybeWhen(
    data: (gateways) => gateways.isNotEmpty ? gateways : appPaymentGateways,
    orElse: () =>
        ref.watch(paymentGatewaysManagerProvider.notifier).visibleGateways,
  );
});
