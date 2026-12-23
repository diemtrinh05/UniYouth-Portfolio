abstract class AuthTokenProvider {
  Future<String?> getAccessToken();
  int get sessionVersion;
}

class InMemoryAuthTokenProvider implements AuthTokenProvider {
  String? _accessToken;
  int _sessionVersion = 0;
  Future<void> _pendingMutation = Future.value();

  @override
  int get sessionVersion => _sessionVersion;

  void setAccessToken(String? token) {
    _sessionVersion++;
    _accessToken = token;
  }

  void applyRefreshedToken(String token) {
    _accessToken = token;
  }

  Future<T> mutateSession<T>(Future<T> Function() mutation) {
    final next = _pendingMutation.then((_) => mutation());
    _pendingMutation = next.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return next;
  }

  @override
  Future<String?> getAccessToken() async {
    return _accessToken;
  }
}
