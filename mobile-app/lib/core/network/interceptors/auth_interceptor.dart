import 'package:dio/dio.dart';

import '../../error/app_error.dart';
import '../../error/app_error_type.dart';
import '../auth_token_provider.dart';

const _authorizationHeader = 'Authorization';
const _sessionVersionKey = 'authSessionVersion';

class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required AuthTokenProvider tokenProvider,
    required Dio Function() dioProvider,
    Future<bool> Function()? tryRefreshToken,
    Future<void> Function()? onUnauthorized,
  }) : _tokenProvider = tokenProvider,
       _dioProvider = dioProvider,
       _tryRefreshToken = tryRefreshToken,
       _onUnauthorized = onUnauthorized;

  final AuthTokenProvider _tokenProvider;
  final Dio Function() _dioProvider;
  final Future<bool> Function()? _tryRefreshToken;
  final Future<void> Function()? _onUnauthorized;
  Future<bool>? _refreshInFlight;
  int? _refreshVersion;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (_isAnonymousRequest(options) ||
        options.extra['skipAuthorization'] == true) {
      options.headers.remove(_authorizationHeader);
      handler.next(options);
      return;
    }

    options.extra[_sessionVersionKey] ??= _tokenProvider.sessionVersion;
    final accessToken = await _tokenProvider.getAccessToken();
    if (options.extra[_sessionVersionKey] != _tokenProvider.sessionVersion) {
      handler.reject(
        DioException(requestOptions: options, type: DioExceptionType.cancel),
      );
      return;
    }
    final hasToken = accessToken != null && accessToken.trim().isNotEmpty;
    final hasAuthorizationHeader = options.headers.containsKey(
      _authorizationHeader,
    );

    if (hasToken && !hasAuthorizationHeader) {
      options.headers[_authorizationHeader] = 'Bearer $accessToken';
    }

    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    if (statusCode == 401 && _shouldHandleUnauthorized(err.requestOptions)) {
      final version = err.requestOptions.extra[_sessionVersionKey];
      if (version != _tokenProvider.sessionVersion) {
        handler.next(err);
        return;
      }
      try {
        final sent = err.requestOptions.headers[_authorizationHeader];
        final current = await _tokenProvider.getAccessToken();
        if (version != _tokenProvider.sessionVersion) {
          handler.next(err);
          return;
        }
        final alreadyRefreshed =
            current != null && current.isNotEmpty && sent != 'Bearer $current';
        final refreshed =
            alreadyRefreshed ||
            await _refreshAccessTokenIfNeeded(version as int);
        if (version != _tokenProvider.sessionVersion) {
          handler.next(err);
          return;
        }
        if (refreshed && err.requestOptions.data is! Stream) {
          final retriedResponse = await _retryRequest(err.requestOptions);
          handler.resolve(retriedResponse);
          return;
        }
        if (!refreshed) await _onUnauthorized?.call();
      } on DioException catch (retryError) {
        if (retryError.response?.statusCode == 401 &&
            version == _tokenProvider.sessionVersion) {
          try {
            await _onUnauthorized?.call();
          } catch (_) {
            // The original request must still complete if local cleanup fails.
          }
        }
        handler.next(retryError);
        return;
      } on AppError catch (refreshError) {
        handler.next(
          err.copyWith(error: refreshError, message: refreshError.message),
        );
        return;
      } catch (_) {
        // A failed refresh transport or storage operation must not leave the
        // original request pending indefinitely.
        handler.next(
          err.copyWith(
            error: const AppError(
              type: AppErrorType.unknown,
              message: 'Không thể làm mới phiên đăng nhập. Vui lòng thử lại.',
            ),
          ),
        );
        return;
      }
    }
    handler.next(err);
  }

  bool _shouldHandleUnauthorized(RequestOptions options) {
    if (options.extra['skipAuthRefresh'] == true) {
      return false;
    }

    if (_isAnonymousRequest(options) ||
        options.extra['skipAuthorization'] == true) {
      return false;
    }

    return true;
  }

  bool _isAnonymousRequest(RequestOptions options) {
    final normalizedPath = options.uri.path.toLowerCase();
    return normalizedPath.endsWith('/api/auth/login') ||
        normalizedPath.endsWith('/health') ||
        normalizedPath.endsWith('/api/auth/forgot-password') ||
        normalizedPath.endsWith('/api/auth/verify-reset-otp') ||
        normalizedPath.endsWith('/api/auth/reset-password') ||
        normalizedPath.endsWith('/api/auth/refresh') ||
        normalizedPath.endsWith('/api/auth/revoke');
  }

  Future<bool> _refreshAccessTokenIfNeeded(int version) async {
    if (_tryRefreshToken == null) {
      return false;
    }

    if (_refreshInFlight != null && _refreshVersion == version) {
      return _refreshInFlight!;
    }

    final future = _tryRefreshToken();
    _refreshVersion = version;
    _refreshInFlight = future;
    try {
      return await future;
    } finally {
      if (identical(_refreshInFlight, future)) {
        _refreshInFlight = null;
      }
    }
  }

  Future<Response<dynamic>> _retryRequest(RequestOptions requestOptions) async {
    final accessToken = await _tokenProvider.getAccessToken();
    if (accessToken == null ||
        accessToken.trim().isEmpty ||
        requestOptions.extra[_sessionVersionKey] !=
            _tokenProvider.sessionVersion) {
      throw DioException(
        requestOptions: requestOptions,
        error: 'Missing refreshed access token.',
      );
    }

    final nextHeaders = Map<String, dynamic>.from(requestOptions.headers)
      ..[_authorizationHeader] = 'Bearer $accessToken';
    final nextExtra = Map<String, dynamic>.from(requestOptions.extra)
      ..['skipAuthRefresh'] = true;

    final nextOptions = requestOptions.copyWith(
      headers: nextHeaders,
      extra: nextExtra,
      data: requestOptions.data is FormData
          ? (requestOptions.data as FormData).clone()
          : requestOptions.data,
    );

    return _dioProvider().fetch<dynamic>(nextOptions);
  }
}
