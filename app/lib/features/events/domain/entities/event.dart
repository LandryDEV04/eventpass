import 'package:equatable/equatable.dart';

enum EventStatus { draft, published, cancelled }

class Event extends Equatable {
  const Event({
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

  final String id;
  final String clubId;
  final String title;
  final String description;
  final String location;
  final DateTime startsAt;
  final DateTime endsAt;
  final EventStatus status;

  /// null = places illimitées (même convention que l’API).
  final int? capacity;
  final int? seatsLeft;
  final String? organizerId;
  final int? confirmedCount;
  final List<String> staffIds;

  bool get isUnlimited => capacity == null;
  bool get isFull => seatsLeft != null && seatsLeft! <= 0;
  bool get isCancelled => status == EventStatus.cancelled;
  bool get isDraft => status == EventStatus.draft;
  bool get hasEnded => endsAt.isBefore(DateTime.now());

  @override
  List<Object?> get props => [
        id,
        clubId,
        title,
        description,
        location,
        startsAt,
        endsAt,
        status,
        capacity,
        seatsLeft,
        organizerId,
        confirmedCount,
        staffIds,
      ];
}

class EventStats extends Equatable {
  const EventStats({
    required this.eventId,
    this.capacity,
    required this.registered,
    required this.waitlisted,
    required this.cancelled,
    required this.checkedIn,
    required this.attendanceRate,
  });

  final String eventId;
  final int? capacity;
  final int registered;
  final int waitlisted;
  final int cancelled;
  final int checkedIn;
  final double attendanceRate;

  @override
  List<Object?> get props => [
        eventId,
        capacity,
        registered,
        waitlisted,
        cancelled,
        checkedIn,
        attendanceRate,
      ];
}
