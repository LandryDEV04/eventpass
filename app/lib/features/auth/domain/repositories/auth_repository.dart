import '../../../../core/result/result.dart';
import '../entities/user.dart';

/// Contrat du domain : aucune dépendance à Flutter ni à Dio.
abstract interface class AuthRepository {
  /// Renvoie l’utilisateur de la session existante, ou null s’il n’y en a pas.
  Future<Result<User?>> restoreSession();

  Future<Result<User>> login({required String email, required String password});

  Future<Result<User>> register({
    required String name,
    required String email,
    required String password,
    UserRole? requestedRole,
  });

  Future<void> logout();
}
