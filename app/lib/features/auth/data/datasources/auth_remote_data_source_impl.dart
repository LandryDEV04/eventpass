import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/dio_error_mapper.dart';
import '../../../../core/storage/token_storage.dart';
import '../../domain/entities/user.dart';
import '../models/user_model.dart';
import 'auth_remote_data_source.dart';

/// Implémentation réelle (API EventPass, /api/v1/auth/*).
class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  AuthRemoteDataSourceImpl(this._dio, this._storage);

  final Dio _dio;
  final TokenStorage _storage;

  @override
  Future<UserModel> login({
    required String email,
    required String password,
  }) {
    return apiCall(() async {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/login',
        data: {'email': email, 'password': password},
      );
      return _saveSession(response.data!);
    });
  }

  @override
  Future<UserModel> register({
    required String name,
    required String email,
    required String password,
    UserRole? requestedRole,
  }) async {
    try {
      return await apiCall(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '/auth/register',
          data: {
            'name': name,
            'email': email,
            'password': password,
            if (requestedRole == UserRole.organizer ||
                requestedRole == UserRole.staff)
              'requestedRole': requestedRole!.name,
          },
        );
        return _saveSession(response.data!);
      });
    } on ConflictException catch (e) {
      // 409 EMAIL_TAKEN -> message affiché sous le champ e-mail.
      if (e.code == 'EMAIL_TAKEN') {
        throw ValidationException(
          e.message,
          {'email': e.message ?? 'Cette adresse e-mail est déjà utilisée'},
        );
      }
      rethrow;
    }
  }

  @override
  Future<UserModel?> currentUser() async {
    if (await _storage.read() == null) return null;
    try {
      return await apiCall(() async {
        final response = await _dio.get<Map<String, dynamic>>('/auth/me');
        return UserModel.fromJson(response.data!['user'] as Map<String, dynamic>);
      });
    } on UnauthorizedException {
      await _storage.clear();
      return null;
    }
  }

  @override
  Future<void> logout() async {
    final tokens = await _storage.read();
    await _storage.clear();
    if (tokens == null) return;
    try {
      // Révoque la session côté serveur (idempotent). Un échec réseau ne doit
      // pas empêcher de se déconnecter localement.
      await _dio.post<void>('/auth/logout',
          data: {'refreshToken': tokens.refreshToken});
    } on DioException {
      // ignoré volontairement
    }
  }

  Future<UserModel> _saveSession(Map<String, dynamic> body) async {
    await _storage.save(AuthTokens(
      accessToken: body['accessToken'] as String,
      refreshToken: body['refreshToken'] as String,
    ));
    return UserModel.fromJson(body['user'] as Map<String, dynamic>);
  }
}
