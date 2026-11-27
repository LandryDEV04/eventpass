import '../../../../core/pagination/paged_result.dart';
import '../../../../core/result/guard_result.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/event.dart';
import '../../domain/repositories/events_repository.dart';
import '../datasources/events_remote_data_source.dart';

class EventsRepositoryImpl implements EventsRepository {
  const EventsRepositoryImpl(this._remote);

  final EventsRemoteDataSource _remote;

  @override
  Future<Result<PagedResult<Event>>> getEvents({
    String query = '',
    int page = 1,
    int limit = 10,
    String scope = 'public',
    String? clubId,
    EventStatus? status,
    bool includePast = false,
  }) =>
      guardResult(() async {
        final result = await _remote.getEvents(
          query: query,
          page: page,
          limit: limit,
          scope: scope,
          clubId: clubId,
          status: status,
          includePast: includePast,
        );
        return PagedResult(
          items: result.items.map((m) => m.toEntity()).toList(),
          page: result.page,
          hasMore: result.hasMore,
        );
      });

  @override
  Future<Result<Event>> getEvent(String id) =>
      guardResult(() async => (await _remote.getEvent(id)).toEntity());

  @override
  Future<Result<Event>> createEvent({
    required String clubId,
    required String title,
    required String description,
    required String location,
    required DateTime startsAt,
    required DateTime endsAt,
    int? capacity,
  }) =>
      guardResult(() async => (await _remote.createEvent(
            clubId: clubId,
            title: title,
            description: description,
            location: location,
            startsAt: startsAt,
            endsAt: endsAt,
            capacity: capacity,
          ))
              .toEntity());

  @override
  Future<Result<Event>> updateEvent(
    String id, {
    String? title,
    String? description,
    String? location,
    DateTime? startsAt,
    DateTime? endsAt,
    int? capacity,
    bool updateCapacity = false,
  }) =>
      guardResult(() async => (await _remote.updateEvent(
            id,
            title: title,
            description: description,
            location: location,
            startsAt: startsAt,
            endsAt: endsAt,
            capacity: capacity,
            updateCapacity: updateCapacity,
          ))
              .toEntity());

  @override
  Future<Result<Event>> publishEvent(String id) =>
      guardResult(() async => (await _remote.publishEvent(id)).toEntity());

  @override
  Future<Result<Event>> cancelEvent(String id) =>
      guardResult(() async => (await _remote.cancelEvent(id)).toEntity());

  @override
  Future<Result<EventStats>> getEventStats(String id) =>
      guardResult(() async => (await _remote.getEventStats(id)).toEntity());

  @override
  Future<Result<Event>> addStaff(String eventId, String email) =>
      guardResult(() async => (await _remote.addStaff(eventId, email)).toEntity());

  @override
  Future<Result<Event>> removeStaff(String eventId, String userId) =>
      guardResult(
          () async => (await _remote.removeStaff(eventId, userId)).toEntity());
}
