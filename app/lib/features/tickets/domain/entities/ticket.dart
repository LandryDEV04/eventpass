import 'package:equatable/equatable.dart';

import '../../../events/domain/entities/event.dart';

enum TicketStatus { confirmed, waitlisted, cancelled, used }

class Ticket extends Equatable {
  const Ticket({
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

  bool get isUpcoming {
    if (status == TicketStatus.cancelled || status == TicketStatus.used) {
      return false;
    }
    if (eventEndsAt != null && eventEndsAt!.isBefore(DateTime.now())) {
      return false;
    }
    return true;
  }

  bool get isCancellable =>
      (status == TicketStatus.confirmed || status == TicketStatus.waitlisted) &&
      (eventStartsAt == null || eventStartsAt!.isAfter(DateTime.now()));

  @override
  List<Object?> get props => [
        id,
        eventId,
        eventTitle,
        eventLocation,
        eventStartsAt,
        eventEndsAt,
        eventStatus,
        userId,
        userName,
        userEmail,
        status,
        waitlistSeq,
        qr,
        usedAt,
        cancelledAt,
        createdAt,
      ];
}
