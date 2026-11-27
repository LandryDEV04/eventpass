import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/ticket.dart';
import '../../domain/repositories/tickets_repository.dart';

sealed class TicketsEvent extends Equatable {
  const TicketsEvent();

  @override
  List<Object?> get props => [];
}

final class TicketsStarted extends TicketsEvent {
  const TicketsStarted({this.statusFilter});

  final TicketStatus? statusFilter;

  @override
  List<Object?> get props => [statusFilter];
}

final class TicketRegisterRequested extends TicketsEvent {
  const TicketRegisterRequested(this.eventId);

  final String eventId;

  @override
  List<Object?> get props => [eventId];
}

final class TicketCancelRequested extends TicketsEvent {
  const TicketCancelRequested(this.ticketId);

  final String ticketId;

  @override
  List<Object?> get props => [ticketId];
}

final class TicketsMessageCleared extends TicketsEvent {
  const TicketsMessageCleared();
}

enum TicketsLoadStatus { initial, loading, success, error }

final class TicketsState extends Equatable {
  const TicketsState({
    this.status = TicketsLoadStatus.initial,
    this.tickets = const [],
    this.statusFilter,
    this.isSubmitting = false,
    this.failure,
    this.actionMessage,
    this.lastUpdatedTicket,
  });

  final TicketsLoadStatus status;
  final List<Ticket> tickets;
  final TicketStatus? statusFilter;
  final bool isSubmitting;
  final Failure? failure;
  final String? actionMessage;
  final Ticket? lastUpdatedTicket;

  List<Ticket> get upcomingTickets =>
      tickets.where((t) => t.isUpcoming).toList();

  List<Ticket> get pastTickets =>
      tickets.where((t) => !t.isUpcoming).toList();

  Ticket? activeTicketForEvent(String eventId) {
    for (final t in tickets) {
      if (t.eventId == eventId && t.status != TicketStatus.cancelled) {
        return t;
      }
    }
    return null;
  }

  TicketsState copyWith({
    TicketsLoadStatus? status,
    List<Ticket>? tickets,
    TicketStatus? statusFilter,
    bool clearStatusFilter = false,
    bool? isSubmitting,
    Failure? failure,
    bool clearFailure = false,
    String? actionMessage,
    bool clearActionMessage = false,
    Ticket? lastUpdatedTicket,
  }) {
    return TicketsState(
      status: status ?? this.status,
      tickets: tickets ?? this.tickets,
      statusFilter:
          clearStatusFilter ? null : (statusFilter ?? this.statusFilter),
      isSubmitting: isSubmitting ?? this.isSubmitting,
      failure: clearFailure ? null : (failure ?? this.failure),
      actionMessage:
          clearActionMessage ? null : (actionMessage ?? this.actionMessage),
      lastUpdatedTicket: lastUpdatedTicket ?? this.lastUpdatedTicket,
    );
  }

  @override
  List<Object?> get props => [
        status,
        tickets,
        statusFilter,
        isSubmitting,
        failure,
        actionMessage,
        lastUpdatedTicket,
      ];
}

class TicketsBloc extends Bloc<TicketsEvent, TicketsState> {
  TicketsBloc(this._repository) : super(const TicketsState()) {
    on<TicketsStarted>(_onLoad, transformer: restartable());
    on<TicketRegisterRequested>(_onRegister, transformer: droppable());
    on<TicketCancelRequested>(_onCancel, transformer: droppable());
    on<TicketsMessageCleared>(
      (e, emit) => emit(
          state.copyWith(clearFailure: true, clearActionMessage: true)),
    );
  }

  final TicketsRepository _repository;

  Future<void> _onLoad(
    TicketsStarted event,
    Emitter<TicketsState> emit,
  ) async {
    emit(state.copyWith(
      status: TicketsLoadStatus.loading,
      statusFilter: event.statusFilter,
      clearStatusFilter: event.statusFilter == null,
      clearFailure: true,
    ));
    final result = await _repository.getMyTickets(
      status: event.statusFilter,
      limit: 50,
    );
    switch (result) {
      case Success(:final value):
        emit(state.copyWith(
          status: TicketsLoadStatus.success,
          tickets: value.items,
        ));
      case Err(:final failure):
        emit(state.copyWith(
          status: TicketsLoadStatus.error,
          failure: failure,
        ));
    }
  }

  Future<void> _onRegister(
    TicketRegisterRequested event,
    Emitter<TicketsState> emit,
  ) async {
    emit(state.copyWith(
      isSubmitting: true,
      clearFailure: true,
      clearActionMessage: true,
    ));
    final result = await _repository.registerForEvent(event.eventId);
    switch (result) {
      case Success(:final value):
        final refreshed = await _repository.getMyTickets(
          status: state.statusFilter,
          limit: 50,
        );
        final list = switch (refreshed) {
          Success(:final value) => value.items,
          Err() => [
              value,
              ...state.tickets.where((t) => t.id != value.id),
            ],
        };
        final msg = value.status == TicketStatus.waitlisted
            ? 'Ajouté en liste d’attente (rang #${value.waitlistSeq ?? '?'}).'
            : 'Inscription confirmée ! Votre billet QR est prêt.';
        emit(state.copyWith(
          status: TicketsLoadStatus.success,
          tickets: list,
          isSubmitting: false,
          actionMessage: msg,
          lastUpdatedTicket: value,
        ));
      case Err(:final failure):
        emit(state.copyWith(isSubmitting: false, failure: failure));
    }
  }

  Future<void> _onCancel(
    TicketCancelRequested event,
    Emitter<TicketsState> emit,
  ) async {
    emit(state.copyWith(
      isSubmitting: true,
      clearFailure: true,
      clearActionMessage: true,
    ));
    final result = await _repository.cancelTicket(event.ticketId);
    switch (result) {
      case Success(:final value):
        final refreshed = await _repository.getMyTickets(
          status: state.statusFilter,
          limit: 50,
        );
        final list = switch (refreshed) {
          Success(:final value) => value.items,
          Err() => state.tickets
              .map((t) => t.id == value.id ? value : t)
              .toList(),
        };
        emit(state.copyWith(
          status: TicketsLoadStatus.success,
          tickets: list,
          isSubmitting: false,
          actionMessage: 'Billet annulé.',
          lastUpdatedTicket: value,
        ));
      case Err(:final failure):
        emit(state.copyWith(isSubmitting: false, failure: failure));
    }
  }
}
