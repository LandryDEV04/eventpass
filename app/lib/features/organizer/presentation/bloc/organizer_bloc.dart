import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/result/result.dart';
import '../../../clubs/domain/entities/club.dart';
import '../../../clubs/domain/repositories/clubs_repository.dart';
import '../../../events/domain/entities/event.dart';
import '../../../events/domain/repositories/events_repository.dart';
import '../../../tickets/domain/entities/ticket.dart';
import '../../../tickets/domain/repositories/tickets_repository.dart';

sealed class OrganizerEvent extends Equatable {
  const OrganizerEvent();

  @override
  List<Object?> get props => [];
}

final class OrganizerDashboardStarted extends OrganizerEvent {
  const OrganizerDashboardStarted({this.statusFilter});

  final EventStatus? statusFilter;

  @override
  List<Object?> get props => [statusFilter];
}

final class OrganizerEventPublished extends OrganizerEvent {
  const OrganizerEventPublished(this.eventId);

  final String eventId;

  @override
  List<Object?> get props => [eventId];
}

final class OrganizerEventCancelled extends OrganizerEvent {
  const OrganizerEventCancelled(this.eventId);

  final String eventId;

  @override
  List<Object?> get props => [eventId];
}

final class OrganizerEventDetailsRequested extends OrganizerEvent {
  const OrganizerEventDetailsRequested(this.eventId);

  final String eventId;

  @override
  List<Object?> get props => [eventId];
}

final class OrganizerStaffAdded extends OrganizerEvent {
  const OrganizerStaffAdded(this.eventId, this.email);

  final String eventId;
  final String email;

  @override
  List<Object?> get props => [eventId, email];
}

final class OrganizerStaffRemoved extends OrganizerEvent {
  const OrganizerStaffRemoved(this.eventId, this.userId);

  final String eventId;
  final String userId;

  @override
  List<Object?> get props => [eventId, userId];
}

enum OrganizerLoadStatus { initial, loading, success, error }

final class OrganizerState extends Equatable {
  const OrganizerState({
    this.status = OrganizerLoadStatus.initial,
    this.events = const [],
    this.clubs = const [],
    this.statsByEvent = const {},
    this.statusFilter,
    this.selectedEvent,
    this.selectedStats,
    this.selectedTickets = const [],
    this.isSubmitting = false,
    this.failure,
    this.actionMessage,
  });

  final OrganizerLoadStatus status;
  final List<Event> events;
  final List<Club> clubs;
  final Map<String, EventStats> statsByEvent;
  final EventStatus? statusFilter;
  final Event? selectedEvent;
  final EventStats? selectedStats;
  final List<Ticket> selectedTickets;
  final bool isSubmitting;
  final Failure? failure;
  final String? actionMessage;

  int get totalEvents => events.length;
  int get totalRegistered =>
      statsByEvent.values.fold(0, (s, st) => s + st.registered);
  int get totalWaitlisted =>
      statsByEvent.values.fold(0, (s, st) => s + st.waitlisted);
  int get totalCheckedIn =>
      statsByEvent.values.fold(0, (s, st) => s + st.checkedIn);

  OrganizerState copyWith({
    OrganizerLoadStatus? status,
    List<Event>? events,
    List<Club>? clubs,
    Map<String, EventStats>? statsByEvent,
    EventStatus? statusFilter,
    bool clearStatusFilter = false,
    Event? selectedEvent,
    EventStats? selectedStats,
    List<Ticket>? selectedTickets,
    bool? isSubmitting,
    Failure? failure,
    bool clearFailure = false,
    String? actionMessage,
    bool clearActionMessage = false,
  }) {
    return OrganizerState(
      status: status ?? this.status,
      events: events ?? this.events,
      clubs: clubs ?? this.clubs,
      statsByEvent: statsByEvent ?? this.statsByEvent,
      statusFilter:
          clearStatusFilter ? null : (statusFilter ?? this.statusFilter),
      selectedEvent: selectedEvent ?? this.selectedEvent,
      selectedStats: selectedStats ?? this.selectedStats,
      selectedTickets: selectedTickets ?? this.selectedTickets,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      failure: clearFailure ? null : (failure ?? this.failure),
      actionMessage:
          clearActionMessage ? null : (actionMessage ?? this.actionMessage),
    );
  }

  @override
  List<Object?> get props => [
        status,
        events,
        clubs,
        statsByEvent,
        statusFilter,
        selectedEvent,
        selectedStats,
        selectedTickets,
        isSubmitting,
        failure,
        actionMessage,
      ];
}

class OrganizerBloc extends Bloc<OrganizerEvent, OrganizerState> {
  OrganizerBloc(this._events, this._clubs, this._tickets)
      : super(const OrganizerState()) {
    on<OrganizerDashboardStarted>(_onLoad, transformer: restartable());
    on<OrganizerEventPublished>(_onPublish, transformer: droppable());
    on<OrganizerEventCancelled>(_onCancel, transformer: droppable());
    on<OrganizerEventDetailsRequested>(_onDetails, transformer: restartable());
    on<OrganizerStaffAdded>(_onAddStaff, transformer: droppable());
    on<OrganizerStaffRemoved>(_onRemoveStaff, transformer: droppable());
  }

  final EventsRepository _events;
  final ClubsRepository _clubs;
  final TicketsRepository _tickets;

  Future<void> _onLoad(
    OrganizerDashboardStarted event,
    Emitter<OrganizerState> emit,
  ) async {
    emit(state.copyWith(
      status: OrganizerLoadStatus.loading,
      statusFilter: event.statusFilter,
      clearStatusFilter: event.statusFilter == null,
      clearFailure: true,
      clearActionMessage: true,
    ));

    final results = await Future.wait([
      _events.getEvents(
        scope: 'managed',
        status: event.statusFilter,
        limit: 50,
      ),
      _clubs.getClubs(limit: 50),
    ]);

    final eventsRes = results[0] as Result<dynamic>;
    final clubsRes = results[1] as Result<dynamic>;

    switch (eventsRes) {
      case Success(:final value):
        final list = value.items as List<Event>;
        final clubs = switch (clubsRes) {
          Success(:final value) => value.items as List<Club>,
          Err() => state.clubs,
        };
        final statsMap = <String, EventStats>{};
        final statCalls = await Future.wait(
          list.take(15).map((e) => _events.getEventStats(e.id)),
        );
        for (var i = 0; i < statCalls.length; i++) {
          final r = statCalls[i];
          if (r is Success<EventStats>) {
            statsMap[list[i].id] = r.value;
          }
        }
        emit(state.copyWith(
          status: OrganizerLoadStatus.success,
          events: list,
          clubs: clubs,
          statsByEvent: statsMap,
        ));
      case Err(:final failure):
        emit(state.copyWith(
          status: OrganizerLoadStatus.error,
          failure: failure,
        ));
    }
  }

  Future<void> _onPublish(
    OrganizerEventPublished event,
    Emitter<OrganizerState> emit,
  ) async {
    emit(state.copyWith(
        isSubmitting: true, clearFailure: true, clearActionMessage: true));
    final res = await _events.publishEvent(event.eventId);
    switch (res) {
      case Success(:final value):
        final updated =
            state.events.map((e) => e.id == value.id ? value : e).toList();
        emit(state.copyWith(
          isSubmitting: false,
          events: updated,
          selectedEvent:
              state.selectedEvent?.id == value.id ? value : state.selectedEvent,
          actionMessage: 'Événement publié !',
        ));
      case Err(:final failure):
        emit(state.copyWith(isSubmitting: false, failure: failure));
    }
  }

  Future<void> _onCancel(
    OrganizerEventCancelled event,
    Emitter<OrganizerState> emit,
  ) async {
    emit(state.copyWith(
        isSubmitting: true, clearFailure: true, clearActionMessage: true));
    final res = await _events.cancelEvent(event.eventId);
    switch (res) {
      case Success(:final value):
        final updated =
            state.events.map((e) => e.id == value.id ? value : e).toList();
        emit(state.copyWith(
          isSubmitting: false,
          events: updated,
          selectedEvent:
              state.selectedEvent?.id == value.id ? value : state.selectedEvent,
          actionMessage: 'Événement annulé.',
        ));
      case Err(:final failure):
        emit(state.copyWith(isSubmitting: false, failure: failure));
    }
  }

  Future<void> _onDetails(
    OrganizerEventDetailsRequested event,
    Emitter<OrganizerState> emit,
  ) async {
    emit(state.copyWith(
        isSubmitting: true, clearFailure: true, clearActionMessage: true));
    final results = await Future.wait([
      _events.getEvent(event.eventId),
      _events.getEventStats(event.eventId),
      _tickets.getEventTickets(event.eventId, limit: 50),
    ]);

    final evtRes = results[0] as Result<Event>;
    final statsRes = results[1] as Result<EventStats>;
    final ticketsRes = results[2] as Result<dynamic>;

    switch (evtRes) {
      case Success(:final value):
        emit(state.copyWith(
          isSubmitting: false,
          selectedEvent: value,
          selectedStats: statsRes is Success<EventStats> ? statsRes.value : null,
          selectedTickets: ticketsRes is Success
              ? (ticketsRes.value.items as List<Ticket>)
              : const [],
        ));
      case Err(:final failure):
        emit(state.copyWith(isSubmitting: false, failure: failure));
    }
  }

  Future<void> _onAddStaff(
    OrganizerStaffAdded event,
    Emitter<OrganizerState> emit,
  ) async {
    emit(state.copyWith(
        isSubmitting: true, clearFailure: true, clearActionMessage: true));
    final res = await _events.addStaff(event.eventId, event.email);
    switch (res) {
      case Success(:final value):
        emit(state.copyWith(
          isSubmitting: false,
          selectedEvent: value,
          actionMessage: 'Personnel d’entrée affecté.',
        ));
      case Err(:final failure):
        emit(state.copyWith(isSubmitting: false, failure: failure));
    }
  }

  Future<void> _onRemoveStaff(
    OrganizerStaffRemoved event,
    Emitter<OrganizerState> emit,
  ) async {
    emit(state.copyWith(
        isSubmitting: true, clearFailure: true, clearActionMessage: true));
    final res = await _events.removeStaff(event.eventId, event.userId);
    switch (res) {
      case Success(:final value):
        emit(state.copyWith(
          isSubmitting: false,
          selectedEvent: value,
          actionMessage: 'Personnel retiré de l’événement.',
        ));
      case Err(:final failure):
        emit(state.copyWith(isSubmitting: false, failure: failure));
    }
  }
}
