import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modeef/core/network/api_client.dart';
import 'package:modeef/core/network/safe_auth_storage.dart';
import 'package:modeef/features/auth/auth_provider.dart';
import 'package:modeef/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:modeef/features/auth/data/models/user_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ThrowingSecureStorage extends FlutterSecureStorage {
  const _ThrowingSecureStorage();

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw PlatformException(code: 'KEYSTORE_ERROR', message: 'BadPaddingException');
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw PlatformException(code: 'KEYSTORE_ERROR', message: 'BadPaddingException');
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw PlatformException(code: 'KEYSTORE_ERROR', message: 'BadPaddingException');
  }

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw PlatformException(code: 'KEYSTORE_ERROR', message: 'BadPaddingException');
  }
}

class _FakePhoneLoginDataSource extends AuthRemoteDataSourceImpl {
  _FakePhoneLoginDataSource(super.dio);

  @override
  Future<UserModel> loginWithPhone({
    required String phone,
    required String code,
    String deviceName = 'flutter-mobile',
  }) async {
    // Exact JSON payload reported by user (email: null)
    final rawData = <String, dynamic>{
      'status': 1,
      'access_token': '96|FVHhc4EGFCoiSDDnWu9PElmtkQRp6yV1yM8Lqb1U7adc7699',
      'token_type': 'Bearer',
      'expires_in': 2592000,
      'refresh_token':
          'Dm7cBYb0JXCntU1xW5Rg5TVHMv5TmRoDISNwl0c17Z7Q6ENlvIuzrOGx5fzrL3SJ',
      'refresh_token_expires_in': 2592000,
      'user': {
        'id': 152,
        'first_name': 'عبدالله',
        'last_name': 'المسلماني',
        'email': null,
        'avatar_url': 'https://modeef-e.com/images/avatar.png',
        'display_name': 'عبدالله المسلماني',
        'need_update_pw': 0,
      },
    };
    return UserModel.fromJson(rawData);
  }

  @override
  Future<UserModel> getProfile() async {
    throw DioException(requestOptions: RequestOptions(path: '/user'));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loginWithPhone succeeds with email:null and failing secure storage',
      () async {
    SharedPreferences.setMockInitialValues({});
    final dio = Dio();
    final container = ProviderContainer(
      overrides: [
        secureStorageProvider.overrideWithValue(const _ThrowingSecureStorage()),
        authRemoteDataSourceProvider
            .overrideWithValue(_FakePhoneLoginDataSource(dio)),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(authProvider.notifier);
    final success = await notifier.loginWithPhone(
      phone: '966500000000',
      code: '123456',
    );

    final authState = container.read(authProvider);
    expect(success, isTrue);
    expect(authState.isAuthenticated, isTrue);
    expect(authState.errorMessage, isNull);
    expect(authState.user?.id, 152);
    expect(authState.user?.displayName, 'عبدالله المسلماني');
    expect(authState.user?.email, '');
    expect(
      authState.user?.token,
      '96|FVHhc4EGFCoiSDDnWu9PElmtkQRp6yV1yM8Lqb1U7adc7699',
    );

    final SafeAuthStorage storage = container.read(safeAuthStorageProvider);
    expect(
      await storage.readToken(),
      '96|FVHhc4EGFCoiSDDnWu9PElmtkQRp6yV1yM8Lqb1U7adc7699',
    );
  });
}
