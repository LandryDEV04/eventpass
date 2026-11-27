import 'package:bloc_test/bloc_test.dart';
import 'package:eventpass/core/error/failure.dart';
import 'package:eventpass/core/pagination/paged_result.dart';
import 'package:eventpass/core/result/result.dart';
import 'package:eventpass/features/events/domain/entities/event.dart';
import 'package:eventpass/features/events/domain/repositories/events_repository.dart';
import 'package:eventpass/features/events/presentation/bloc/events_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockEventsRepository extends Mock implements EventsRepository {}

void main() {
  late MockEventsRepository repository;

  final event = Event(
    id: '1',
    clubId: 'c1',
    title: 'Soirée culturelle',
    description: '',
    location: 'Amphi A',
    startsAt: DateTime(2026, 12, 1, 18),
    endsAt: DateTime(2026, 12, 1, 21),
    status: EventStatus.published,
    capacity: 100,
    seatsLeft: 90,
  );
  final page = PagedResult(items: [event], page: 1, hasMore: false);

  setUp(() => repository = MockEventsRepository());

  void stubGetEvents(Result<PagedResult<Event>> result) {
    when(() => repository.getEvents(
          query: any(named: 'query'),
          page: any(named: 'page'),
        )).thenAnswer((_) async => result);
  }

  group('EventsBloc', () {
    blocTest<EventsBloc, EventsState>(
      'émet loading puis success quand le chargement réussit',
      setUp: () => stubGetEvents(Success(page)),
      build: () => EventsBloc(repository),
      act: (bloc) => bloc.add(const EventsStarted()),
      expect: () => [
        const EventsState(status: EventsStatus.loading),
        EventsState(status: EventsStatus.success, events: [event]),
      ],
    );

    blocTest<EventsBloc, EventsState>(
      'émet loading puis error quand le chargement échoue',
      setUp: () => stubGetEvents(
       const Err<PagedResult<Event>>(NetworkFailure()),
      ),
      build: () => EventsBloc(repository),
      act: (bloc) => bloc.add(const EventsStarted()),
      expect: () => [
        const EventsState(status: EventsStatus.loading),
        const EventsState(
          status: EventsStatus.error,
          failure: NetworkFailure(),
        ),
      ],
    );

    blocTest<EventsBloc, EventsState>(
      'la recherche est débouncée : une seule requête pour une saisie rapide',
      setUp: () => stubGetEvents(Success(page)),
      build: () => EventsBloc(repository),
      act: (bloc) {
        bloc
          ..add(const EventsSearchChanged('s'))
          ..add(const EventsSearchChanged('sa'))
          ..add(const EventsSearchChanged('sal'));
      },
      wait: const Duration(milliseconds: 500),
      verify: (_) {
        verify(() => repository.getEvents(query: 'sal', page: 1)).called(1);
        verifyNever(() => repository.getEvents(query: 's', page: 1));
      },
    );

    blocTest<EventsBloc, EventsState>(
      'la page suivante est ajoutée à la liste existante',
      setUp: () {
        when(() => repository.getEvents(query: '', page: 1)).thenAnswer(
          (_) async => Success(PagedResult(items: [event], page: 1, hasMore: true)),
        );
        when(() => repository.getEvents(query: '', page: 2)).thenAnswer(
          (_) async => Success(PagedResult(items: [event], page: 2, hasMore: false)),
        );
      },
      build: () => EventsBloc(repository),
      act: (bloc) async {
        bloc.add(const EventsStarted());
        await Future<void>.delayed(const Duration(milliseconds: 50));
        bloc.add(const EventsNextPageRequested());
      },
      wait: const Duration(milliseconds: 100),
      verify: (bloc) {
        expect(bloc.state.events.length, 2);
        expect(bloc.state.hasMore, isFalse);
        expect(bloc.state.page, 2);
      },
    );
  });
}
