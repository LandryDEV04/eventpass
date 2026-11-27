import '../../domain/entities/event.dart';

/// DTO calqué sur `eventView` de l’API.
class EventModel {
  const EventModel({
    required this.id,
    required this.clubId,
    required this.title,
    required this.description,
    required this.location,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    this.capacity,
    this.seatsLeft,
    this.organizerId,
    this.confirmedCount,
    this.staffIds = const [],
  });

  factory EventModel.fromJson(Map<String, dynamic> json) => EventModel(
        id: json['id'] as String,
        clubId: json['club'] as String,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        location: json['location'] as String,
        startsAt: DateTime.parse(json['startsAt'] as String).toLocal(),
        endsAt: DateTime.parse(json['endsAt'] as String).toLocal(),
        status: EventStatus.values.byName(json['status'] as String),
        capacity: json['capacity'] as int?,
        seatsLeft: json['seatsLeft'] as int?,
        organizerId: json['organizer'] as String?,
        confirmedCount: json['confirmedCount'] as int?,
        staffIds: (json['staff'] as List?)?.cast<String>() ?? const [],
      );

  final String id;
  final String clubId;
  final String title;
  final String description;
  final String location;
  final DateTime startsAt;
  final DateTime endsAt;
  final EventStatus status;
  final int? capacity;
  final int? seatsLeft;
  final String? organizerId;
  final int? confirmedCount;
  final List<String> staffIds;

  Event toEntity() => Event(
        id: id,
        clubId: clubId,
        title: title,
        description: description,
        location: location,
        startsAt: startsAt,
        endsAt: endsAt,
        status: status,
        capacity: capacity,
        seatsLeft: seatsLeft,
        organizerId: organizerId,
        confirmedCount: confirmedCount,
        staffIds: staffIds,
      );
}

class EventStatsModel {
  const EventStatsModel({
    required this.eventId,
    this.capacity,
    required this.registered,
    required this.waitlisted,
    required this.cancelled,
    required this.checkedIn,
    required this.attendanceRate,
  });

  factory EventStatsModel.fromJson(Map<String, dynamic> json) => EventStatsModel(
        eventId: json['eventId'] as String,
        capacity: json['capacity'] as int?,
        registered: json['registered'] as int,
        waitlisted: json['waitlisted'] as int,
        cancelled: json['cancelled'] as int,
        checkedIn: json['checkedIn'] as int,
        attendanceRate: (json['attendanceRate'] as num).toDouble(),
      );

  final String eventId;
  final int? capacity;
  final int registered;
  final int waitlisted;
  final int cancelled;
  final int checkedIn;
  final double attendanceRate;

  EventStats toEntity() => EventStats(
        eventId: eventId,
        capacity: capacity,
        registered: registered,
        waitlisted: waitlisted,
        cancelled: cancelled,
        checkedIn: checkedIn,
        attendanceRate: attendanceRate,
      );
}
