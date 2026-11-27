import '../../../../core/pagination/paged_result.dart';
import '../../../../core/result/result.dart';
import '../entities/club.dart';

abstract interface class ClubsRepository {
  Future<Result<PagedResult<Club>>> getClubs({
    String query = '',
    int page = 1,
    int limit = 20,
  });

  Future<Result<Club>> createClub({
    required String name,
    String description = '',
  });
}
