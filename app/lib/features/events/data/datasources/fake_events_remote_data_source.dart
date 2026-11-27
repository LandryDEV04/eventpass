import '../../../../core/error/exceptions.dart';
import '../../../../core/fake/fake_campus_store.dart';
import '../../../../core/pagination/paged_result.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/entities/event.dart';
import '../models/event_model.dart';
import 'events_remote_data_source.dart';

class FakeEventsRemoteDataSource implements EventsRemoteDataSource {
  FakeEventsRemoteDataSource(this._store);

  final FakeCampusStore _store;

  @override
  Future<PagedResult<EventModel>> getEvents({
    required String query,
    required int page,
    required int limit,
    String scope = 'public',
    String? clubId,
    EventStatus? status,
    bool includePast = false,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (query.toLowerCase() == 'erreur') throw const ServerException();

    final actor = _store.currentUser;
    final now = DateTime.now();
    final q = query.trim().toLowerCase();

    final filtered = _store.events.where((e) {
      if (scope == 'managed') {
        if (actor == null ||
            (actor.role != UserRole.organizer && actor.role != UserRole.admin)) {
          throw const ForbiddenException('Réservé aux organisateurs');
        }
        if (actor.role == UserRole.organizer && e.organizerId != actor.id) {
          return false;
        }
        if (status != null && e.status != status) return false;
      } else if (scope == 'assigned') {
        if (actor == null ||
            (actor.role != UserRole.staff && actor.role != UserRole.admin)) {
          throw const ForbiddenException('Réservé au personnel');
        }
        if (actor.role == UserRole.staff && !e.staffIds.contains(actor.id)) {
          return false;
        }
        if (e.status != EventStatus.published) return false;
      } else {
        if (e.status != EventStatus.published) return false;
        if (!includePast && e.endsAt.isBefore(now)) return false;
      }

      if (clubId != null && clubId.isNotEmpty && e.clubId != clubId) {
        return false;
      }
      if (q.isNotEmpty &&
          !e.title.toLowerCase().contains(q) &&
          !e.location.toLowerCase().contains(q) &&
          !e.description.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

    final start = (page - 1) * limit;
    final items = filtered.skip(start).take(limit).toList();
    return PagedResult(
      items: items,
      page: page,
      hasMore: start + items.length < filtered.length,
    );
  }

  @override
  Future<EventModel> getEvent(String id) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return _store.getEventById(id);
  }

  @override
  Future<EventModel> createEvent({
    required String clubId,
    required String title,
    required String description,
    required String location,
    required DateTime startsAt,
    required DateTime endsAt,
    int? capacity,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return _store.createEvent(
      clubId: clubId,
      title: title,
      description: description,
      location: location,
      startsAt: startsAt,
      endsAt: endsAt,
      capacity: capacity,
    );
  }

  @override
  Future<EventModel> updateEvent(
    String id, {
    String? title,
    String? description,
    String? location,
    DateTime? startsAt,
    DateTime? endsAt,
    int? capacity,
    bool updateCapacity = false,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return _store.updateEvent(
      id,
      title: title,
      description: description,
      location: location,
      startsAt: startsAt,
      endsAt: endsAt,
      capacity: capacity,
      updateCapacity: updateCapacity,
    );
  }

  @override
  Future<EventModel> publishEvent(String id) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return _store.publishEvent(id);
  }

  @override
  Future<EventModel> cancelEvent(String id) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return _store.cancelEvent(id);
  }

  @override
  Future<EventStatsModel> getEventStats(String id) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final stats = _store.getEventStats(id);
    return EventStatsModel(
      eventId: stats.eventId,
      capacity: stats.capacity,
      registered: stats.registered,
      waitlisted: stats.waitlisted,
      cancelled: stats.cancelled,
      checkedIn: stats.checkedIn,
      attendanceRate: stats.attendanceRate,
    );
  }

  @override
  Future<EventModel> addStaff(String eventId, String email) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return _store.addStaff(eventId, email);
  }

  @override
  Future<EventModel> removeStaff(String eventId, String userId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return _store.removeStaff(eventId, userId);
  }
}
