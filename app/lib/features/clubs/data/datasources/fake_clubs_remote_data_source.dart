import '../../../../core/fake/fake_campus_store.dart';
import '../../../../core/pagination/paged_result.dart';
import '../models/club_model.dart';
import 'clubs_remote_data_source.dart';

class FakeClubsRemoteDataSource implements ClubsRemoteDataSource {
  FakeClubsRemoteDataSource(this._store);

  final FakeCampusStore _store;

  @override
  Future<PagedResult<ClubModel>> getClubs({
    required String query,
    required int page,
    required int limit,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final q = query.trim().toLowerCase();
    final filtered = _store.clubs
        .where((c) =>
            q.isEmpty ||
            c.name.toLowerCase().contains(q) ||
            c.description.toLowerCase().contains(q))
        .toList();
    final start = (page - 1) * limit;
    final items = filtered.skip(start).take(limit).toList();
    return PagedResult(
      items: items,
      page: page,
      hasMore: start + items.length < filtered.length,
    );
  }

  @override
  Future<ClubModel> createClub({
    required String name,
    required String description,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return _store.createClub(name, description);
  }
}
