import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uniyouth_app/core/network/auth_token_provider.dart';
import 'package:uniyouth_app/core/network/interceptors/auth_interceptor.dart';

void main() {
  test(
    'late concurrent 401s reuse a rotated token within the same session',
    () async {
      final tokens = InMemoryAuthTokenProvider()..setAccessToken('old');
      var refreshes = 0;
      final slow = Completer<void>();
      final slowStarted = Completer<void>();
      final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
      dio.httpClientAdapter = _Adapter((request) async {
        if (request.headers['Authorization'] == 'Bearer new') {
          return ResponseBody.fromString('ok', 200);
        }
        if (request.path == '/slow') {
          slowStarted.complete();
          await slow.future;
        }
        return ResponseBody.fromString('Unauthorized', 401);
      });
      dio.interceptors.add(
        AuthInterceptor(
          tokenProvider: tokens,
          dioProvider: () => dio,
          tryRefreshToken: () async {
            refreshes++;
            tokens.applyRefreshedToken('new');
            return true;
          },
        ),
      );
      final first = dio.get('/slow');
      await slowStarted.future;
      expect((await dio.get('/fast')).statusCode, 200);
      slow.complete();
      expect((await first).statusCode, 200);
      expect(refreshes, 1);
    },
  );

  test(
    'an old account 401 cannot refresh, replay, or clear a new session',
    () async {
      final tokens = InMemoryAuthTokenProvider()..setAccessToken('old');
      final started = Completer<void>();
      final release = Completer<void>();
      var sends = 0;
      var refreshes = 0;
      var clears = 0;
      final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
      dio.httpClientAdapter = _Adapter((request) async {
        sends++;
        started.complete();
        await release.future;
        return ResponseBody.fromString('Unauthorized', 401);
      });
      dio.interceptors.add(
        AuthInterceptor(
          tokenProvider: tokens,
          dioProvider: () => dio,
          tryRefreshToken: () async {
            refreshes++;
            return true;
          },
          onUnauthorized: () async {
            clears++;
          },
        ),
      );
      final pending = dio.get('/protected');
      final rejected = expectLater(pending, throwsA(isA<DioException>()));
      await started.future;
      tokens.setAccessToken('different-account');
      release.complete();
      await rejected;
      expect([sends, refreshes, clears], [1, 0, 0]);
    },
  );

  test(
    'refresh failure completes protected request without clearing session',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
        ..httpClientAdapter = _UnauthorizedAdapter();
      final tokens = InMemoryAuthTokenProvider()..setAccessToken('synthetic');
      var unauthorized = 0;
      var refreshAttempts = 0;
      final interceptor = AuthInterceptor(
        tokenProvider: tokens,
        dioProvider: () => dio,
        tryRefreshToken: () async {
          refreshAttempts++;
          throw StateError('transport unavailable');
        },
        onUnauthorized: () async {
          unauthorized++;
        },
      );
      dio.interceptors.add(interceptor);
      await expectLater(
        dio.get('/api/users/me').timeout(const Duration(seconds: 2)),
        throwsA(isA<DioException>()),
      );
      expect(unauthorized, 0);
      expect(refreshAttempts, 1);
    },
  );

  test(
    'protected request without a token refreshes; login never refreshes',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
        ..httpClientAdapter = _UnauthorizedAdapter();
      final tokens = InMemoryAuthTokenProvider();
      var attempts = 0;
      var unauthorized = 0;
      dio.interceptors.add(
        AuthInterceptor(
          tokenProvider: tokens,
          dioProvider: () => dio,
          tryRefreshToken: () async {
            attempts++;
            return false;
          },
          onUnauthorized: () async {
            unauthorized++;
          },
        ),
      );
      await expectLater(dio.get('/api/users/me'), throwsA(isA<DioException>()));
      expect(attempts, 1);
      expect(unauthorized, 1);
      await expectLater(
        dio.post('/api/auth/login'),
        throwsA(isA<DioException>()),
      );
      expect(attempts, 1);
      expect(unauthorized, 1);
    },
  );
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);
  final Future<ResponseBody> Function(RequestOptions) respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => respond(options);

  @override
  void close({bool force = false}) {}
}

class _UnauthorizedAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString('Unauthorized', 401);

  @override
  void close({bool force = false}) {}
}
