import 'dart:convert';

import '../../../core/storage/secure_key_value_storage.dart';
import '../../../domain/entities/auth/auth_session.dart';
import 'auth_session_repository.dart';

class SecureAuthSessionRepository implements AuthSessionRepository {
  SecureAuthSessionRepository({required SecureKeyValueStorage storage})
    : _storage = storage;

  final SecureKeyValueStorage _storage;

  static const _sessionKey = 'auth.session.v2';
  static const _tokenKey = 'auth.token';
  static const _expiresAtKey = 'auth.expiresAt';
  static const _refreshTokenKey = 'auth.refreshToken';
  static const _refreshExpiresAtKey = 'auth.refreshExpiresAt';

  @override
  Future<void> saveSession(AuthSession session) async {
    await _storage.write(
      key: _sessionKey,
      value: jsonEncode({
        'token': session.token,
        'expiresAt': session.expiresAt.toIso8601String(),
        'refreshToken': session.refreshToken,
        'refreshExpiresAt': session.refreshTokenExpiresAt?.toIso8601String(),
      }),
    );
    await _clearLegacySession();
  }

  @override
  Future<AuthSession?> readSession() async {
    final stored = await _storage.read(key: _sessionKey);
    if (stored != null) {
      try {
        final data = jsonDecode(stored) as Map<String, dynamic>;
        return _parseSession(
          data['token'] as String?,
          data['expiresAt'] as String?,
          data['refreshToken'] as String?,
          data['refreshExpiresAt'] as String?,
        );
      } on FormatException {
        return null;
      } on TypeError {
        return null;
      }
    }
    final token = await _storage.read(key: _tokenKey);
    final expiresAtRaw = await _storage.read(key: _expiresAtKey);
    final refreshToken = await _storage.read(key: _refreshTokenKey);
    final refreshExpiresAtRaw = await _storage.read(key: _refreshExpiresAtKey);

    return _parseSession(
      token,
      expiresAtRaw,
      refreshToken,
      refreshExpiresAtRaw,
    );
  }

  AuthSession? _parseSession(
    String? token,
    String? expiresAtRaw,
    String? refreshToken,
    String? refreshExpiresAtRaw,
  ) {
    if (token == null || token.trim().isEmpty) {
      return null;
    }
    if (expiresAtRaw == null || expiresAtRaw.trim().isEmpty) {
      return null;
    }

    final parsedExpiresAt = DateTime.tryParse(expiresAtRaw);
    final parsedRefreshExpiresAt = DateTime.tryParse(refreshExpiresAtRaw ?? '');
    if (parsedExpiresAt == null) {
      return null;
    }

    return AuthSession(
      token: token,
      expiresAt: parsedExpiresAt,
      refreshToken: refreshToken,
      refreshTokenExpiresAt: parsedRefreshExpiresAt,
    );
  }

  @override
  Future<void> clearSession() async {
    await _clearLegacySession();
    await _storage.delete(key: _sessionKey);
  }

  Future<void> _clearLegacySession() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _expiresAtKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _refreshExpiresAtKey);
  }
}
