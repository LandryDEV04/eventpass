import '../../../../core/fake/fake_campus_store.dart';
import '../../domain/entities/user.dart';
import '../models/user_model.dart';
import 'auth_remote_data_source.dart';

/// Faux backend en mémoire relié à [FakeCampusStore].
class FakeAuthRemoteDataSource implements AuthRemoteDataSource {
  FakeAuthRemoteDataSource(this._store);

  final FakeCampusStore _store;

  static const _latency = Duration(milliseconds: 350);

  @override
  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(_latency);
    return _store.login(email, password);
  }

  @override
  Future<UserModel> register({
    required String name,
    required String email,
    required String password,
    UserRole? requestedRole,
  }) async {
    await Future<void>.delayed(_latency);
    return _store.register(
      name: name,
      email: email,
      password: password,
      requestedRole: requestedRole,
    );
  }

  @override
  Future<UserModel?> currentUser() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return _store.currentUser;
  }

  @override
  Future<void> logout() async {
    _store.currentUser = null;
  }
}
