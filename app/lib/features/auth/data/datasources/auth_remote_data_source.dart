import '../../domain/entities/user.dart';
import '../models/user_model.dart';

/// Source de données distante. Lève des AppException (jamais de Failure ici).
abstract interface class AuthRemoteDataSource {
  Future<UserModel> login({required String email, required String password});

  Future<UserModel> register({
    required String name,
    required String email,
    required String password,
    UserRole? requestedRole,
  });

  Future<UserModel?> currentUser();

  Future<void> logout();
}
