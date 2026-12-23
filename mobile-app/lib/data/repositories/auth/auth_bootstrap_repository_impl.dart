import '../../../core/error/app_error.dart';
import '../../../core/error/app_error_type.dart';
import '../../../core/network/auth_token_provider.dart';
import '../../datasources/remote/users_remote_datasource.dart';
import 'auth_bootstrap_repository.dart';
import 'auth_session_repository.dart';

class AuthBootstrapRepositoryImpl implements AuthBootstrapRepository {
  AuthBootstrapRepositoryImpl({
    required AuthSessionRepository authSessionRepository,
    required UsersRemoteDataSource usersRemoteDataSource,
    required InMemoryAuthTokenProvider tokenProvider,
  }) : _authSessionRepository = authSessionRepository,
       _usersRemoteDataSource = usersRemoteDataSource,
       _tokenProvider = tokenProvider;

  final AuthSessionRepository _authSessionRepository;
  final UsersRemoteDataSource _usersRemoteDataSource;
  final InMemoryAuthTokenProvider _tokenProvider;

  @override
  Future<AuthBootstrapStatus> bootstrap() async {
    if (!await hasLocalSession()) {
      return AuthBootstrapStatus.unauthenticated;
    }
    final version = _tokenProvider.sessionVersion;

    try {
      await _usersRemoteDataSource.getMyProfile();
      return AuthBootstrapStatus.authenticated;
    } on AppError catch (error) {
      if (error.type == AppErrorType.unauthorized) {
        await _tokenProvider.mutateSession(() async {
          if (_tokenProvider.sessionVersion != version) return;
          _tokenProvider.setAccessToken(null);
          await _authSessionRepository.clearSession();
        });
      }
      return AuthBootstrapStatus.unauthenticated;
    }
  }

  @override
  Future<bool> hasLocalSession() => _tokenProvider.mutateSession(() async {
    final inMemoryToken = await _tokenProvider.getAccessToken();
    if (inMemoryToken != null && inMemoryToken.trim().isNotEmpty) {
      return true;
    }

    final session = await _authSessionRepository.readSession();
    if (session == null) {
      return false;
    }

    _tokenProvider.setAccessToken(session.token);
    return true;
  });
}
