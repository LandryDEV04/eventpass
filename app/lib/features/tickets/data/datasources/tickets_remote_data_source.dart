import '../../../../core/pagination/paged_result.dart';
import '../../domain/entities/ticket.dart';

abstract interface class TicketsRemoteDataSource {
  Future<Ticket> registerForEvent(String eventId);
  Future<Ticket> cancelTicket(String ticketId);
  Future<Ticket> getTicket(String ticketId);

  Future<PagedResult<Ticket>> getMyTickets({
    TicketStatus? status,
    required int page,
    required int limit,
  });

  Future<PagedResult<Ticket>> getEventTickets(
    String eventId, {
    TicketStatus? status,
    required int page,
    required int limit,
  });
}
