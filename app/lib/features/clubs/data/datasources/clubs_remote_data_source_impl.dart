import 'package:dio/dio.dart';

import '../../../../core/network/dio_error_mapper.dart';
import '../../../../core/pagination/paged_result.dart';
import '../models/club_model.dart';
import 'clubs_remote_data_source.dart';

class ClubsRemoteDataSourceImpl implements ClubsRemoteDataSource {
  ClubsRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<PagedResult<ClubModel>> getClubs({
    required String query,
    required int page,
    required int limit,
  }) {
    return apiCall(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/clubs',
        queryParameters: {
          'page': page,
          'limit': limit,
          if (query.isNotEmpty) 'q': query,
        },
      );
      final body = response.data!;
      final items = (body['data'] as List)
          .cast<Map<String, dynamic>>()
          .map(ClubModel.fromJson)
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
  Future<ClubModel> createClub({
    required String name,
    required String description,
  }) {
    return apiCall(() async {
      final response = await _dio.post<Map<String, dynamic>>(
        '/clubs',
        data: {'name': name, 'description': description},
      );
      return ClubModel.fromJson(
          response.data!['club'] as Map<String, dynamic>);
    });
  }
}
