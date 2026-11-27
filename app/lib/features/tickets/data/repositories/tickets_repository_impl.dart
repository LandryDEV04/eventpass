import '../../../../core/pagination/paged_result.dart';
import '../../../../core/result/guard_result.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/ticket.dart';
import '../../domain/repositories/tickets_repository.dart';
import '../datasources/tickets_remote_data_source.dart';

class TicketsRepositoryImpl implements TicketsRepository {
  const TicketsRepositoryImpl(this._remote);

  final TicketsRemoteDataSource _remote;

  @override
  Future<Result<Ticket>> registerForEvent(String eventId) =>
      guardResult(() => _remote.registerForEvent(eventId));

  @override
  Future<Result<Ticket>> cancelTicket(String ticketId) =>
      guardResult(() => _remote.cancelTicket(ticketId));

  @override
  Future<Result<Ticket>> getTicket(String ticketId) =>
      guardResult(() => _remote.getTicket(ticketId));

  @override
  Future<Result<PagedResult<Ticket>>> getMyTickets({
    TicketStatus? status,
    int page = 1,
    int limit = 20,
  }) =>
      guardResult(
          () => _remote.getMyTickets(status: status, page: page, limit: limit));

  @override
  Future<Result<PagedResult<Ticket>>> getEventTickets(
    String eventId, {
    TicketStatus? status,
    int page = 1,
    int limit = 30,
  }) =>
      guardResult(() => _remote.getEventTickets(eventId,
          status: status, page: page, limit: limit));
}
