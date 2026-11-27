import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/fake/fake_campus_store.dart';
import '../../../../core/network/dio_error_mapper.dart';
import '../../../../core/pagination/paged_result.dart';
import '../../../../core/result/guard_result.dart';
import '../../../../core/result/result.dart';
import '../../../auth/data/models/user_model.dart';
import '../../../auth/domain/entities/user.dart';

abstract interface class AdminUsersRepository {
  Future<Result<PagedResult<User>>> getUsers({
    UserRole? role,
    bool pendingOnly = false,
    int page = 1,
    int limit = 30,
  });

  Future<Result<User>> updateUser(
    String id, {
    UserRole? role,
    bool clearRequestedRole = false,
    bool? isActive,
  });
}

abstract interface class AdminUsersRemoteDataSource {
  Future<PagedResult<UserModel>> getUsers({
    UserRole? role,
    bool pendingOnly = false,
    required int page,
    required int limit,
  });

  Future<UserModel> updateUser(
    String id, {
    UserRole? role,
    bool clearRequestedRole = false,
    bool? isActive,
  });
}

class AdminUsersRemoteDataSourceImpl implements AdminUsersRemoteDataSource {
  AdminUsersRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<PagedResult<UserModel>> getUsers({
    UserRole? role,
    bool pendingOnly = false,
    required int page,
    required int limit,
  }) {
    return apiCall(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/admin/users',
        queryParameters: {
          'page': page,
          'limit': limit,
          if (role != null) 'role': role.name,
          if (pendingOnly) 'pendingRole': 'true',
        },
      );
      final body = response.data!;
      final items = (body['data'] as List)
          .cast<Map<String, dynamic>>()
          .map(UserModel.fromJson)
          .toList();
      final meta = body['meta'] as Map<String, dynamic>;
      final currentPage = meta['page'] as int;
      final totalPages = meta['totalPages'] as int;
      return PagedResult(
        items: items,
        page: currentPage,
        hasMore: currentPage < totalPages,
      );
    });
  }

  @override
  Future<UserModel> updateUser(
    String id, {
    UserRole? role,
    bool clearRequestedRole = false,
    bool? isActive,
  }) {
    return apiCall(() async {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/admin/users/$id',
        data: {
          if (role != null) 'role': role.name,
          if (clearRequestedRole) 'requestedRole': null,
          if (isActive != null) 'isActive': isActive,
        },
      );
      return UserModel.fromJson(
          response.data!['user'] as Map<String, dynamic>);
    });
  }
}

class FakeAdminUsersRemoteDataSource implements AdminUsersRemoteDataSource {
  FakeAdminUsersRemoteDataSource(this._store);

  final FakeCampusStore _store;

  @override
  Future<PagedResult<UserModel>> getUsers({
    UserRole? role,
    bool pendingOnly = false,
    required int page,
    required int limit,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final actor = _store.requireUser();
    if (actor.role != UserRole.admin) throw const ForbiddenException();
    final filtered = _store.users.where((u) {
      if (role != null && u.role != role) return false;
      if (pendingOnly && u.requestedRole == null) return false;
      return true;
    }).toList();
    final start = (page - 1) * limit;
    final items = filtered.skip(start).take(limit).toList();
    return PagedResult(
      items: items,
      page: page,
      hasMore: start + items.length < filtered.length,
    );
  }

  @override
  Future<UserModel> updateUser(
    String id, {
    UserRole? role,
    bool clearRequestedRole = false,
    bool? isActive,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final actor = _store.requireUser();
    if (actor.role != UserRole.admin) throw const ForbiddenException();
    if (id == actor.id) {
      throw const ConflictException(
          'Un administrateur ne peut pas modifier son propre compte',
          'SELF_UPDATE');
    }
    final idx = _store.users.indexWhere((u) => u.id == id);
    if (idx < 0) throw const NotFoundException('Utilisateur introuvable');
    final cur = _store.users[idx];
    final updated = UserModel(
      id: cur.id,
      name: cur.name,
      email: cur.email,
      role: role ?? cur.role,
      requestedRole: clearRequestedRole ? null : cur.requestedRole,
      isActive: isActive ?? cur.isActive,
    );
    _store.users[idx] = updated;
    return updated;
  }
}

class AdminUsersRepositoryImpl implements AdminUsersRepository {
  const AdminUsersRepositoryImpl(this._remote);

  final AdminUsersRemoteDataSource _remote;

  @override
  Future<Result<PagedResult<User>>> getUsers({
    UserRole? role,
    bool pendingOnly = false,
    int page = 1,
    int limit = 30,
  }) =>
      guardResult(() async {
        final r = await _remote.getUsers(
          role: role,
          pendingOnly: pendingOnly,
          page: page,
          limit: limit,
        );
        return PagedResult(
          items: r.items.map((m) => m.toEntity()).toList(),
          page: r.page,
          hasMore: r.hasMore,
        );
      });

  @override
  Future<Result<User>> updateUser(
    String id, {
    UserRole? role,
    bool clearRequestedRole = false,
    bool? isActive,
  }) =>
      guardResult(() async => (await _remote.updateUser(
            id,
            role: role,
            clearRequestedRole: clearRequestedRole,
            isActive: isActive,
          ))
              .toEntity());
}
