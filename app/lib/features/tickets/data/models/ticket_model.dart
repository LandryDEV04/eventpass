import '../../../events/domain/entities/event.dart';
import '../../domain/entities/ticket.dart';

class TicketModel {
  const TicketModel({
    required this.id,
    required this.eventId,
    required this.eventTitle,
    required this.eventLocation,
    this.eventStartsAt,
    this.eventEndsAt,
    this.eventStatus,
    required this.userId,
    this.userName,
    this.userEmail,
    required this.status,
    this.waitlistSeq,
    this.qr,
    this.usedAt,
    this.cancelledAt,
    this.createdAt,
  });

  factory TicketModel.fromJson(Map<String, dynamic> json) {
    final rawEvent = json['event'];
    String eventId = '';
    String eventTitle = 'Événement';
    String eventLocation = '';
    DateTime? startsAt;
    DateTime? endsAt;
    EventStatus? eventStatus;
    if (rawEvent is Map<String, dynamic>) {
      eventId = rawEvent['id'] as String? ?? '';
      eventTitle = rawEvent['title'] as String? ?? 'Événement';
      eventLocation = rawEvent['location'] as String? ?? '';
      if (rawEvent['startsAt'] is String) {
        startsAt = DateTime.parse(rawEvent['startsAt'] as String).toLocal();
      }
      if (rawEvent['endsAt'] is String) {
        endsAt = DateTime.parse(rawEvent['endsAt'] as String).toLocal();
      }
      if (rawEvent['status'] is String) {
        eventStatus = EventStatus.values.byName(rawEvent['status'] as String);
      }
    } else if (rawEvent is String) {
      eventId = rawEvent;
    }

    final rawUser = json['user'];
    String userId = '';
    String? userName;
    String? userEmail;
    if (rawUser is Map<String, dynamic>) {
      userId = rawUser['id'] as String? ?? '';
      userName = rawUser['name'] as String?;
      userEmail = rawUser['email'] as String?;
    } else if (rawUser is String) {
      userId = rawUser;
    }

    return TicketModel(
      id: json['id'] as String,
      eventId: eventId,
      eventTitle: eventTitle,
      eventLocation: eventLocation,
      eventStartsAt: startsAt,
      eventEndsAt: endsAt,
      eventStatus: eventStatus,
      userId: userId,
      userName: userName,
      userEmail: userEmail,
      status: TicketStatus.values.byName(json['status'] as String),
      waitlistSeq: json['waitlistSeq'] as int?,
      qr: json['qr'] as String?,
      usedAt: json['usedAt'] is String
          ? DateTime.parse(json['usedAt'] as String).toLocal()
          : null,
      cancelledAt: json['cancelledAt'] is String
          ? DateTime.parse(json['cancelledAt'] as String).toLocal()
          : null,
      createdAt: json['createdAt'] is String
          ? DateTime.parse(json['createdAt'] as String).toLocal()
          : null,
    );
  }

  final String id;
  final String eventId;
  final String eventTitle;
  final String eventLocation;
  final DateTime? eventStartsAt;
  final DateTime? eventEndsAt;
  final EventStatus? eventStatus;
  final String userId;
  final String? userName;
  final String? userEmail;
  final TicketStatus status;
  final int? waitlistSeq;
  final String? qr;
  final DateTime? usedAt;
  final DateTime? cancelledAt;
  final DateTime? createdAt;

  Ticket toEntity() => Ticket(
        id: id,
        eventId: eventId,
        eventTitle: eventTitle,
        eventLocation: eventLocation,
        eventStartsAt: eventStartsAt,
        eventEndsAt: eventEndsAt,
        eventStatus: eventStatus,
        userId: userId,
        userName: userName,
        userEmail: userEmail,
        status: status,
        waitlistSeq: waitlistSeq,
        qr: qr,
        usedAt: usedAt,
        cancelledAt: cancelledAt,
        createdAt: createdAt,
      );
}
