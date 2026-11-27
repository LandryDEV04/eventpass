import '../../../../core/pagination/paged_result.dart';
import '../../domain/entities/event.dart';
import '../models/event_model.dart';

abstract interface class EventsRemoteDataSource {
  Future<PagedResult<EventModel>> getEvents({
    required String query,
    required int page,
    required int limit,
    String scope = 'public',
    String? clubId,
    EventStatus? status,
    bool includePast = false,
  });

  Future<EventModel> getEvent(String id);

  Future<EventModel> createEvent({
    required String clubId,
    required String title,
    required String description,
    required String location,
    required DateTime startsAt,
    required DateTime endsAt,
    int? capacity,
  });

  Future<EventModel> updateEvent(
    String id, {
    String? title,
    String? description,
    String? location,
    DateTime? startsAt,
    DateTime? endsAt,
    int? capacity,
    bool updateCapacity = false,
  });

  Future<EventModel> publishEvent(String id);
  Future<EventModel> cancelEvent(String id);
  Future<EventStatsModel> getEventStats(String id);
  Future<EventModel> addStaff(String eventId, String email);
  Future<EventModel> removeStaff(String eventId, String userId);
}
