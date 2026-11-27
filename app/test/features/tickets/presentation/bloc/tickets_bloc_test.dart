import 'package:bloc_test/bloc_test.dart';
import 'package:eventpass/core/error/failure.dart';
import 'package:eventpass/core/pagination/paged_result.dart';
import 'package:eventpass/core/result/result.dart';
import 'package:eventpass/features/tickets/domain/entities/ticket.dart';
import 'package:eventpass/features/tickets/domain/repositories/tickets_repository.dart';
import 'package:eventpass/features/tickets/presentation/bloc/tickets_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockTicketsRepository extends Mock implements TicketsRepository {}

void main() {
  late MockTicketsRepository repository;

  final ticket = Ticket(
    id: 't1',
    eventId: 'e1',
    eventTitle: 'Concert du campus',
    eventLocation: 'Cour centrale',
    eventStartsAt: DateTime(2027, 1, 15, 20),
    eventEndsAt: DateTime(2027, 1, 15, 23),
    userId: 'u1',
    status: TicketStatus.confirmed,
    qr: 'EP1.e1.t1.n1.sig',
  );

  setUp(() => repository = MockTicketsRepository());

  group('TicketsBloc', () {
    blocTest<TicketsBloc, TicketsState>(
      'TicketsStarted charge les billets de l’utilisateur',
      setUp: () => when(() => repository.getMyTickets(
            status: any(named: 'status'),
            page: any(named: 'page'),
            limit: any(named: 'limit'),
          )).thenAnswer(
        (_) async => Success(PagedResult(items: [ticket], page: 1, hasMore: false)),
      ),
      build: () => TicketsBloc(repository),
      act: (bloc) => bloc.add(const TicketsStarted()),
      expect: () => [
        const TicketsState(status: TicketsLoadStatus.loading),
        TicketsState(status: TicketsLoadStatus.success, tickets: [ticket]),
      ],
    );

    blocTest<TicketsBloc, TicketsState>(
      'TicketRegisterRequested expose une erreur en cas de conflit',
      setUp: () => when(() => repository.registerForEvent('e1')).thenAnswer(
        (_) async => const Err<Ticket>(
            ConflictFailure('Déjà inscrit', code: 'ALREADY_REGISTERED')),
      ),
      build: () => TicketsBloc(repository),
      act: (bloc) => bloc.add(const TicketRegisterRequested('e1')),
      expect: () => [
        const TicketsState(isSubmitting: true),
        const TicketsState(
          isSubmitting: false,
          failure: ConflictFailure('Déjà inscrit', code: 'ALREADY_REGISTERED'),
        ),
      ],
    );
  });
}
