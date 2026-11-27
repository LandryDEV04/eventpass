import '../../../../core/result/guard_result.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._remote);

  final AuthRemoteDataSource _remote;

  @override
  Future<Result<User?>> restoreSession() =>
      guardResult(() async => (await _remote.currentUser())?.toEntity());

  @override
  Future<Result<User>> login({
    required String email,
    required String password,
  }) =>
      guardResult(() async =>
          (await _remote.login(email: email, password: password)).toEntity());

  @override
  Future<Result<User>> register({
    required String name,
    required String email,
    required String password,
    UserRole? requestedRole,
  }) =>
      guardResult(() async => (await _remote.register(
            name: name,
            email: email,
            password: password,
            requestedRole: requestedRole,
          ))
              .toEntity());

  @override
  Future<void> logout() => _remote.logout();
}
