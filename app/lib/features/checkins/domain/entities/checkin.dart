import 'package:equatable/equatable.dart';

class CheckInRecord extends Equatable {
  const CheckInRecord({
    required this.id,
    required this.eventId,
    required this.ticketId,
    required this.staffId,
    required this.mode,
    required this.scannedAt,
    this.clientOpId,
    this.holderName,
  });

  final String id;
  final String eventId;
  final String ticketId;
  final String staffId;
  final String mode;
  final DateTime scannedAt;
  final String? clientOpId;
  final String? holderName;

  @override
  List<Object?> get props => [
        id,
        eventId,
        ticketId,
        staffId,
        mode,
        scannedAt,
        clientOpId,
        holderName,
      ];
}

class ScanSuccessResult extends Equatable {
  const ScanSuccessResult({required this.checkIn, this.holderName});

  final CheckInRecord checkIn;
  final String? holderName;

  @override
  List<Object?> get props => [checkIn, holderName];
}

class SyncScanItemResult extends Equatable {
  const SyncScanItemResult({
    required this.clientOpId,
    required this.status,
    this.code,
    this.message,
  });

  final String clientOpId;
  final String status; // accepted | already_synced | rejected
  final String? code;
  final String? message;

  @override
  List<Object?> get props => [clientOpId, status, code, message];
}
