import '../../../../core/pagination/paged_result.dart';
import '../../../../core/result/result.dart';
import '../entities/event.dart';

abstract interface class EventsRepository {
  Future<Result<PagedResult<Event>>> getEvents({
    String query = '',
    int page = 1,
    int limit = 10,
    String scope = 'public',
    String? clubId,
    EventStatus? status,
    bool includePast = false,
  });

  Future<Result<Event>> getEvent(String id);

  Future<Result<Event>> createEvent({
    required String clubId,
    required String title,
    required String description,
    required String location,
    required DateTime startsAt,
    required DateTime endsAt,
    int? capacity,
  });

  Future<Result<Event>> updateEvent(
    String id, {
    String? title,
    String? description,
    String? location,
    DateTime? startsAt,
    DateTime? endsAt,
    int? capacity,
    bool updateCapacity = false,
  });

  Future<Result<Event>> publishEvent(String id);
  Future<Result<Event>> cancelEvent(String id);
  Future<Result<EventStats>> getEventStats(String id);
  Future<Result<Event>> addStaff(String eventId, String email);
  Future<Result<Event>> removeStaff(String eventId, String userId);
}
