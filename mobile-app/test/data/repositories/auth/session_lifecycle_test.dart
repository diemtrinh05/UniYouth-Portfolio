import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uniyouth_app/core/network/auth_token_provider.dart';
import 'package:uniyouth_app/core/storage/secure_key_value_storage.dart';
import 'package:uniyouth_app/data/datasources/remote/auth_remote_datasource.dart';
import 'package:uniyouth_app/data/repositories/auth/auth_session_lifecycle_repository.dart';
import 'package:uniyouth_app/data/repositories/auth/secure_auth_session_repository.dart';
import 'package:uniyouth_app/domain/entities/auth/auth_session.dart';

void main() {
  final expiration = DateTime.now().add(const Duration(days: 1));
  AuthSession session(String token, String refreshToken) => AuthSession(
    token: token,
    expiresAt: expiration,
    refreshToken: refreshToken,
    refreshTokenExpiresAt: expiration,
  );

  test('refresh waits for pending login before reading credentials', () async {
    final storage = SecureAuthSessionRepository(storage: _MemoryStorage());
    await storage.saveSession(session('old', 'old-refresh'));
    final tokens = InMemoryAuthTokenProvider()..setAccessToken('old');
    final stored = Completer<void>();
    final finishLogin = Completer<void>();
    final login = tokens.mutateSession(() async {
      await storage.saveSession(session('new-user', 'new-refresh'));
      stored.complete();
      await finishLogin.future;
      tokens.setAccessToken('new-user');
    });
    await stored.future;
    var refreshRequests = 0;
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            refreshRequests++;
            handler.reject(DioException(requestOptions: options));
          },
        ),
      );
    final lifecycle = AuthSessionLifecycleRepository(
      authRemoteDataSource: AuthRemoteDataSource(dio: dio),
      authSessionRepository: storage,
      tokenProvider: tokens,
    );
    final refresh = lifecycle.tryRefreshSession();
    finishLogin.complete();
    await login;
    expect(await refresh, isFalse);
    expect(refreshRequests, 0);
    expect((await storage.readSession())?.refreshToken, 'new-refresh');
  });

  test(
    'legacy session restores and next save uses one secure record',
    () async {
      final storage = _MemoryStorage();
      storage.values.addAll({
        'auth.token': 'legacy',
        'auth.expiresAt': expiration.toIso8601String(),
        'auth.refreshToken': 'legacy-refresh',
        'auth.refreshExpiresAt': expiration.toIso8601String(),
      });
      final repo = SecureAuthSessionRepository(storage: storage);
      expect((await repo.readSession())?.token, 'legacy');
      await repo.saveSession(session('updated', 'rotated'));
      expect(storage.values.keys, ['auth.session.v2']);
      expect((await repo.readSession())?.refreshToken, 'rotated');
      await repo.clearSession();
      expect(await repo.readSession(), isNull);
    },
  );

  test(
    'concurrent refresh is shared and late refresh cannot replace a new login',
    () async {
      final storage = SecureAuthSessionRepository(storage: _MemoryStorage());
      await storage.saveSession(session('old', 'old-refresh'));
      final tokens = InMemoryAuthTokenProvider()..setAccessToken('old');
      final started = Completer<void>();
      final release = Completer<void>();
      var requests = 0;
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) async {
              requests++;
              started.complete();
              await release.future;
              handler.resolve(
                Response(
                  requestOptions: options,
                  data: {
                    'data': {
                      'token': 'late',
                      'expiresAt': expiration.toIso8601String(),
                      'refreshToken': 'late-refresh',
                      'refreshTokenExpiresAt': expiration.toIso8601String(),
                    },
                  },
                ),
              );
            },
          ),
        );
      final lifecycle = AuthSessionLifecycleRepository(
        authRemoteDataSource: AuthRemoteDataSource(dio: dio),
        authSessionRepository: storage,
        tokenProvider: tokens,
      );
      final first = lifecycle.tryRefreshSession();
      final second = lifecycle.tryRefreshSession();
      await started.future;
      await tokens.mutateSession(() async {
        await storage.saveSession(session('new-user', 'new-refresh'));
        tokens.setAccessToken('new-user');
      });
      release.complete();
      expect(await Future.wait([first, second]), [false, false]);
      expect(requests, 1);
      expect((await storage.readSession())?.token, 'new-user');
      expect(await tokens.getAccessToken(), 'new-user');
    },
  );
}

class _MemoryStorage implements SecureKeyValueStorage {
  final values = <String, String>{};
  @override
  Future<String?> read({required String key}) async => values[key];
  @override
  Future<void> write({required String key, required String value}) async {
    values[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    values.remove(key);
  }
}
