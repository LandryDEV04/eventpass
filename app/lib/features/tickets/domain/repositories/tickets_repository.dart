import '../../../../core/pagination/paged_result.dart';
import '../../../../core/result/result.dart';
import '../entities/ticket.dart';

abstract interface class TicketsRepository {
  Future<Result<Ticket>> registerForEvent(String eventId);
  Future<Result<Ticket>> cancelTicket(String ticketId);
  Future<Result<Ticket>> getTicket(String ticketId);

  Future<Result<PagedResult<Ticket>>> getMyTickets({
    TicketStatus? status,
    int page = 1,
    int limit = 20,
  });

  Future<Result<PagedResult<Ticket>>> getEventTickets(
    String eventId, {
    TicketStatus? status,
    int page = 1,
    int limit = 30,
  });
}
