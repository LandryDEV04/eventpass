import '../../../../core/pagination/paged_result.dart';
import '../../../../core/result/guard_result.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/club.dart';
import '../../domain/repositories/clubs_repository.dart';
import '../datasources/clubs_remote_data_source.dart';

class ClubsRepositoryImpl implements ClubsRepository {
  const ClubsRepositoryImpl(this._remote);

  final ClubsRemoteDataSource _remote;

  @override
  Future<Result<PagedResult<Club>>> getClubs({
    String query = '',
    int page = 1,
    int limit = 20,
  }) =>
      guardResult(() async {
        final result =
            await _remote.getClubs(query: query, page: page, limit: limit);
        return PagedResult(
          items: result.items.map((m) => m.toEntity()).toList(),
          page: result.page,
          hasMore: result.hasMore,
        );
      });

  @override
  Future<Result<Club>> createClub({
    required String name,
    String description = '',
  }) =>
      guardResult(() async =>
          (await _remote.createClub(name: name, description: description))
              .toEntity());
}
