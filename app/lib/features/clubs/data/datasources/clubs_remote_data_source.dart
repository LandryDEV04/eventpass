import '../../../../core/pagination/paged_result.dart';
import '../models/club_model.dart';

abstract interface class ClubsRemoteDataSource {
  Future<PagedResult<ClubModel>> getClubs({
    required String query,
    required int page,
    required int limit,
  });

  Future<ClubModel> createClub({
    required String name,
    required String description,
  });
}
