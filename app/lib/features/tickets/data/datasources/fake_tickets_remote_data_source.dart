import '../../../../core/error/exceptions.dart';
import '../../../../core/fake/fake_campus_store.dart';
import '../../../../core/pagination/paged_result.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/entities/ticket.dart';
import 'tickets_remote_data_source.dart';

class FakeTicketsRemoteDataSource implements TicketsRemoteDataSource {
  FakeTicketsRemoteDataSource(this._store);

  final FakeCampusStore _store;

  @override
  Future<Ticket> registerForEvent(String eventId) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final record = _store.registerForEvent(eventId);
    return _store.toTicketEntity(record);
  }

  @override
  Future<Ticket> cancelTicket(String ticketId) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final record = _store.cancelTicket(ticketId);
    return _store.toTicketEntity(record);
  }

  @override
  Future<Ticket> getTicket(String ticketId) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final actor = _store.requireUser();
    final t = _store.tickets.where((x) => x.id == ticketId).firstOrNull;
    if (t == null) throw const NotFoundException('Billet introuvable');
    final isOwner = t.userId == actor.id;
    if (!isOwner) {
      final event = _store.events.where((e) => e.id == t.eventId).firstOrNull;
      final canManage = actor.role == UserRole.admin ||
          (event != null && event.organizerId == actor.id);
      if (!canManage) throw const NotFoundException('Billet introuvable');
    }
    return _store.toTicketEntity(t, includeQr: isOwner);
  }

  @override
  Future<PagedResult<Ticket>> getMyTickets({
    TicketStatus? status,
    required int page,
    required int limit,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final actor = _store.requireUser();
    final filtered = _store.tickets
        .where((t) =>
            t.userId == actor.id && (status == null || t.status == status))
        .map((t) => _store.toTicketEntity(t))
        .toList();
    final start = (page - 1) * limit;
    final items = filtered.skip(start).take(limit).toList();
    return PagedResult(
      items: items,
      page: page,
      hasMore: start + items.length < filtered.length,
    );
  }

  @override
  Future<PagedResult<Ticket>> getEventTickets(
    String eventId, {
    TicketStatus? status,
    required int page,
    required int limit,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final actor = _store.requireUser();
    final event = _store.events.where((e) => e.id == eventId).firstOrNull;
    if (event == null) throw const NotFoundException('Événement introuvable');
    if (actor.role != UserRole.admin && event.organizerId != actor.id) {
      throw const ForbiddenException();
    }
    final filtered = _store.tickets
        .where((t) =>
            t.eventId == eventId && (status == null || t.status == status))
        .map((t) => _store.toTicketEntity(t, includeQr: false))
        .toList();
    final start = (page - 1) * limit;
    final items = filtered.skip(start).take(limit).toList();
    return PagedResult(
      items: items,
      page: page,
      hasMore: start + items.length < filtered.length,
    );
  }
}
