import 'package:bloc_test/bloc_test.dart';
import 'package:eventpass/core/pagination/paged_result.dart';
import 'package:eventpass/core/result/result.dart';
import 'package:eventpass/core/storage/local_prefs.dart';
import 'package:eventpass/features/checkins/domain/entities/checkin.dart';
import 'package:eventpass/features/checkins/domain/repositories/checkins_repository.dart';
import 'package:eventpass/features/checkins/presentation/bloc/scanner_bloc.dart';
import 'package:eventpass/features/events/domain/entities/event.dart';
import 'package:eventpass/features/events/domain/repositories/events_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockCheckInsRepository extends Mock implements CheckInsRepository {}

class MockEventsRepository extends Mock implements EventsRepository {}

class _MemoryLocalPrefs implements LocalPrefs {
  final Set<String> _favs = {};
  final List<OfflineScanEntry> _outbox = [];
  bool _offline = false;

  @override
  Future<void> addOfflineScan(OfflineScanEntry entry) async =>
      _outbox.add(entry);

  @override
  Future<List<OfflineScanEntry>> getAllOfflineScans() async =>
      List.unmodifiable(_outbox);

  @override
  Future<Set<String>> getFavoriteEventIds() async => Set.unmodifiable(_favs);

  @override
  Future<bool> getOfflineMode() async => _offline;

  @override
  Future<List<OfflineScanEntry>> getOfflineScans(String eventId) async =>
      _outbox.where((e) => e.eventId == eventId).toList();

  @override
  Future<void> removeOfflineScans(List<String> clientOpIds) async {
    _outbox.removeWhere((e) => clientOpIds.contains(e.clientOpId));
  }

  @override
  Future<void> setOfflineMode(bool enabled) async => _offline = enabled;

  @override
  Future<Set<String>> toggleFavoriteEvent(String eventId) async {
    if (!_favs.add(eventId)) _favs.remove(eventId);
    return Set.unmodifiable(_favs);
  }
}

void main() {
  late MockCheckInsRepository checkIns;
  late MockEventsRepository events;
  late _MemoryLocalPrefs prefs;

  final evt = Event(
    id: 'e1',
    clubId: 'c1',
    title: 'Concert',
    description: '',
    location: 'Cour',
    startsAt: DateTime(2027, 1, 15, 20),
    endsAt: DateTime(2027, 1, 15, 23),
    status: EventStatus.published,
  );

  setUp(() {
    checkIns = MockCheckInsRepository();
    events = MockEventsRepository();
    prefs = _MemoryLocalPrefs();

    when(() => events.getEvents(
          scope: any(named: 'scope'),
          limit: any(named: 'limit'),
        )).thenAnswer(
      (_) async => Success(PagedResult(items: [evt], page: 1, hasMore: false)),
    );
    when(() => checkIns.getEventCheckIns(
          any(),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        )).thenAnswer(
      (_) async => const Success(PagedResult(items: [], page: 1, hasMore: false)),
    );
  });

  group('ScannerBloc', () {
    blocTest<ScannerBloc, ScannerState>(
      'scan hors ligne enregistre dans la file locale et affiche le feedback',
      build: () => ScannerBloc(checkIns, events, prefs),
      act: (bloc) async {
        bloc.add(const ScannerStarted());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const ScannerOfflineToggled(true));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const ScannerPayloadSubmitted('EP1.e1.t1.n1.sig'));
      },
      wait: const Duration(milliseconds: 80),
      verify: (bloc) {
        expect(bloc.state.offlineMode, isTrue);
        expect(bloc.state.pendingOutbox.length, 1);
        expect(bloc.state.feedback?.type, ScanOutcomeType.queuedOffline);
      },
    );

    blocTest<ScannerBloc, ScannerState>(
      'scan en ligne valide un billet et met à jour le feedback',
      setUp: () => when(() => checkIns.scanOnline('EP1.e1.t1.n1.sig')).thenAnswer(
        (_) async => Success(
          ScanSuccessResult(
            checkIn: CheckInRecord(
              id: 'chk1',
              eventId: 'e1',
              ticketId: 't1',
              staffId: 's1',
              mode: 'online',
              scannedAt: DateTime(2027, 1, 15, 20),
              holderName: 'Alice',
            ),
            holderName: 'Alice',
          ),
        ),
      ),
      build: () => ScannerBloc(checkIns, events, prefs),
      act: (bloc) async {
        bloc.add(const ScannerStarted());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const ScannerPayloadSubmitted('EP1.e1.t1.n1.sig'));
      },
      wait: const Duration(milliseconds: 80),
      verify: (bloc) {
        expect(bloc.state.feedback?.type, ScanOutcomeType.valid);
        expect(bloc.state.feedback?.subtitle, contains('Alice'));
      },
    );
  });
}
