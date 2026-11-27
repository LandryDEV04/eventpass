import 'dart:math';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/result/result.dart';
import '../../../../core/storage/local_prefs.dart';
import '../../../events/domain/entities/event.dart';
import '../../../events/domain/repositories/events_repository.dart';
import '../../domain/entities/checkin.dart';
import '../../domain/repositories/checkins_repository.dart';

sealed class ScannerEvent extends Equatable {
  const ScannerEvent();

  @override
  List<Object?> get props => [];
}

final class ScannerStarted extends ScannerEvent {
  const ScannerStarted({this.preferredScope = 'assigned'});

  final String preferredScope;

  @override
  List<Object?> get props => [preferredScope];
}

final class ScannerEventSelected extends ScannerEvent {
  const ScannerEventSelected(this.eventId);

  final String eventId;

  @override
  List<Object?> get props => [eventId];
}

final class ScannerOfflineToggled extends ScannerEvent {
  const ScannerOfflineToggled(this.offline);

  final bool offline;

  @override
  List<Object?> get props => [offline];
}

final class ScannerPayloadSubmitted extends ScannerEvent {
  const ScannerPayloadSubmitted(this.payload);

  final String payload;

  @override
  List<Object?> get props => [payload];
}

final class ScannerSyncRequested extends ScannerEvent {
  const ScannerSyncRequested();
}

final class ScannerFeedbackCleared extends ScannerEvent {
  const ScannerFeedbackCleared();
}

enum ScannerLoadStatus { initial, loading, ready, error }

enum ScanOutcomeType { valid, queuedOffline, invalid }

final class ScanFeedback extends Equatable {
  const ScanFeedback({
    required this.type,
    required this.title,
    required this.subtitle,
  });

  final ScanOutcomeType type;
  final String title;
  final String subtitle;

  @override
  List<Object?> get props => [type, title, subtitle];
}

final class ScannerState extends Equatable {
  const ScannerState({
    this.status = ScannerLoadStatus.initial,
    this.events = const [],
    this.selectedEventId,
    this.checkIns = const [],
    this.pendingOutbox = const [],
    this.offlineMode = false,
    this.isProcessing = false,
    this.feedback,
    this.failure,
    this.syncMessage,
  });

  final ScannerLoadStatus status;
  final List<Event> events;
  final String? selectedEventId;
  final List<CheckInRecord> checkIns;
  final List<OfflineScanEntry> pendingOutbox;
  final bool offlineMode;
  final bool isProcessing;
  final ScanFeedback? feedback;
  final Failure? failure;
  final String? syncMessage;

  Event? get selectedEvent {
    for (final e in events) {
      if (e.id == selectedEventId) return e;
    }
    return null;
  }

  ScannerState copyWith({
    ScannerLoadStatus? status,
    List<Event>? events,
    String? selectedEventId,
    List<CheckInRecord>? checkIns,
    List<OfflineScanEntry>? pendingOutbox,
    bool? offlineMode,
    bool? isProcessing,
    ScanFeedback? feedback,
    bool clearFeedback = false,
    Failure? failure,
    bool clearFailure = false,
    String? syncMessage,
    bool clearSyncMessage = false,
  }) {
    return ScannerState(
      status: status ?? this.status,
      events: events ?? this.events,
      selectedEventId: selectedEventId ?? this.selectedEventId,
      checkIns: checkIns ?? this.checkIns,
      pendingOutbox: pendingOutbox ?? this.pendingOutbox,
      offlineMode: offlineMode ?? this.offlineMode,
      isProcessing: isProcessing ?? this.isProcessing,
      feedback: clearFeedback ? null : (feedback ?? this.feedback),
      failure: clearFailure ? null : (failure ?? this.failure),
      syncMessage: clearSyncMessage ? null : (syncMessage ?? this.syncMessage),
    );
  }

  @override
  List<Object?> get props => [
        status,
        events,
        selectedEventId,
        checkIns,
        pendingOutbox,
        offlineMode,
        isProcessing,
        feedback,
        failure,
        syncMessage,
      ];
}

class ScannerBloc extends Bloc<ScannerEvent, ScannerState> {
  ScannerBloc(this._checkIns, this._events, this._prefs)
      : super(const ScannerState()) {
    on<ScannerStarted>(_onStarted, transformer: restartable());
    on<ScannerEventSelected>(_onEventSelected, transformer: restartable());
    on<ScannerOfflineToggled>(_onOfflineToggled);
    on<ScannerPayloadSubmitted>(_onPayloadSubmitted, transformer: droppable());
    on<ScannerSyncRequested>(_onSyncRequested, transformer: droppable());
    on<ScannerFeedbackCleared>(
      (e, emit) => emit(
          state.copyWith(clearFeedback: true, clearSyncMessage: true)),
    );
  }

  final CheckInsRepository _checkIns;
  final EventsRepository _events;
  final LocalPrefs _prefs;
  final _rng = Random();

  Future<void> _onStarted(
    ScannerStarted event,
    Emitter<ScannerState> emit,
  ) async {
    emit(state.copyWith(status: ScannerLoadStatus.loading, clearFailure: true));
    final offline = await _prefs.getOfflineMode();
    var eventsRes = await _events.getEvents(
      scope: event.preferredScope,
      limit: 50,
    );
    if (eventsRes is Err && event.preferredScope == 'assigned') {
      eventsRes = await _events.getEvents(scope: 'managed', limit: 50);
    }
    switch (eventsRes) {
      case Success(:final value):
        final list = value.items;
        final selected = state.selectedEventId != null &&
                list.any((e) => e.id == state.selectedEventId)
            ? state.selectedEventId
            : (list.isNotEmpty ? list.first.id : null);
        emit(state.copyWith(
          status: ScannerLoadStatus.ready,
          events: list,
          selectedEventId: selected,
          offlineMode: offline,
        ));
        if (selected != null) {
          await _loadEventHistory(emit, selected);
        }
      case Err(:final failure):
        emit(state.copyWith(
          status: ScannerLoadStatus.error,
          failure: failure,
          offlineMode: offline,
        ));
    }
  }

  Future<void> _onEventSelected(
    ScannerEventSelected event,
    Emitter<ScannerState> emit,
  ) async {
    emit(state.copyWith(
      selectedEventId: event.eventId,
      clearFeedback: true,
      clearSyncMessage: true,
    ));
    await _loadEventHistory(emit, event.eventId);
  }

  Future<void> _loadEventHistory(
    Emitter<ScannerState> emit,
    String eventId,
  ) async {
    final pending = await _prefs.getOfflineScans(eventId);
    final historyRes = await _checkIns.getEventCheckIns(eventId, limit: 50);
    switch (historyRes) {
      case Success(:final value):
        emit(state.copyWith(
          checkIns: value.items,
          pendingOutbox: pending,
        ));
      case Err():
        emit(state.copyWith(pendingOutbox: pending));
    }
  }

  Future<void> _onOfflineToggled(
    ScannerOfflineToggled event,
    Emitter<ScannerState> emit,
  ) async {
    await _prefs.setOfflineMode(event.offline);
    emit(state.copyWith(offlineMode: event.offline));
  }

  Future<void> _onPayloadSubmitted(
    ScannerPayloadSubmitted event,
    Emitter<ScannerState> emit,
  ) async {
    final payload = event.payload.trim();
    if (payload.isEmpty || state.selectedEventId == null) return;
    final eventId = state.selectedEventId!;

    emit(state.copyWith(
      isProcessing: true,
      clearFeedback: true,
      clearSyncMessage: true,
    ));

    if (state.offlineMode) {
      final opId =
          'op-${DateTime.now().millisecondsSinceEpoch}-${_rng.nextInt(9999)}';
      await _prefs.addOfflineScan(OfflineScanEntry(
        clientOpId: opId,
        eventId: eventId,
        payload: payload,
        scannedAt: DateTime.now(),
      ));
      final pending = await _prefs.getOfflineScans(eventId);
      emit(state.copyWith(
        isProcessing: false,
        pendingOutbox: pending,
        feedback: ScanFeedback(
          type: ScanOutcomeType.queuedOffline,
          title: 'Scan enregistré hors ligne',
          subtitle:
              'Ajouté à la file locale ($opId). Synchronisez dès le retour du réseau.',
        ),
      ));
      return;
    }

    final result = await _checkIns.scanOnline(payload);
    switch (result) {
      case Success(:final value):
        await _loadEventHistory(emit, eventId);
        final holder = value.holderName ?? 'Participant';
        final eventTitle = state.selectedEvent?.title ?? 'Événement';
        emit(state.copyWith(
          isProcessing: false,
          feedback: ScanFeedback(
            type: ScanOutcomeType.valid,
            title: 'Billet valide !',
            subtitle: 'Nom : $holder\nÉvénement : $eventTitle',
          ),
        ));
      case Err(:final failure):
        emit(state.copyWith(
          isProcessing: false,
          feedback: ScanFeedback(
            type: ScanOutcomeType.invalid,
            title: 'Billet refusé',
            subtitle: failure.message,
          ),
        ));
    }
  }

  Future<void> _onSyncRequested(
    ScannerSyncRequested event,
    Emitter<ScannerState> emit,
  ) async {
    final eventId = state.selectedEventId;
    if (eventId == null || state.pendingOutbox.isEmpty) return;

    emit(state.copyWith(isProcessing: true, clearSyncMessage: true));
    final batch = state.pendingOutbox.take(100).toList();
    final res = await _checkIns.syncOfflineScans(eventId, batch);
    switch (res) {
      case Success(:final value):
        final doneIds = value.map((r) => r.clientOpId).toList();
        await _prefs.removeOfflineScans(doneIds);
        await _loadEventHistory(emit, eventId);
        final accepted =
            value.where((r) => r.status == 'accepted').length;
        final replayed =
            value.where((r) => r.status == 'already_synced').length;
        final rejected =
            value.where((r) => r.status == 'rejected').length;
        emit(state.copyWith(
          isProcessing: false,
          syncMessage:
              'Synchronisation terminée : $accepted accepté(s), $replayed déjà synchronisé(s), $rejected rejeté(s).',
        ));
      case Err(:final failure):
        emit(state.copyWith(
          isProcessing: false,
          syncMessage: 'Échec de synchronisation : ${failure.message}',
        ));
    }
  }
}
