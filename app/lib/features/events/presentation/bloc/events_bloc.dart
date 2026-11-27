import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:stream_transform/stream_transform.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/event.dart';
import '../../domain/repositories/events_repository.dart';

part 'events_event.dart';
part 'events_state.dart';

/// Debounce de la saisie + annulation de la recherche précédente (restartable).
EventTransformer<E> _debounceRestartable<E>(Duration duration) {
  return (events, mapper) =>
      restartable<E>().call(events.debounce(duration), mapper);
}

class EventsBloc extends Bloc<EventsEvent, EventsState> {
  EventsBloc(this._repository) : super(const EventsState()) {
    on<EventsStarted>(
      (event, emit) =>
          _fetchFirstPage(emit, query: state.query, clubId: state.clubId),
      transformer: restartable(),
    );
    on<EventsSearchChanged>(
      _onSearchChanged,
      transformer: _debounceRestartable(const Duration(milliseconds: 300)),
    );
    on<EventsClubFilterChanged>(
      _onClubFilterChanged,
      transformer: restartable(),
    );
    // droppable : on ignore les demandes de page tant qu’une page est en cours.
    on<EventsNextPageRequested>(_onNextPage, transformer: droppable());
  }

  final EventsRepository _repository;

  Future<void> _onSearchChanged(
    EventsSearchChanged event,
    Emitter<EventsState> emit,
  ) async {
    final query = event.query.trim();
    if (query == state.query && state.status == EventsStatus.success) return;
    await _fetchFirstPage(emit, query: query, clubId: state.clubId);
  }

  Future<void> _onClubFilterChanged(
    EventsClubFilterChanged event,
    Emitter<EventsState> emit,
  ) async {
    if (event.clubId == state.clubId && state.status == EventsStatus.success) {
      return;
    }
    await _fetchFirstPage(emit, query: state.query, clubId: event.clubId);
  }

  Future<void> _fetchFirstPage(
    Emitter<EventsState> emit, {
    required String query,
    String? clubId,
  }) async {
    emit(state.copyWith(
      status: EventsStatus.loading,
      query: query,
      clubId: clubId,
      clearClubId: clubId == null,
      clearFailure: true,
    ));
    final result = clubId == null
        ? await _repository.getEvents(query: query, page: 1)
        : await _repository.getEvents(query: query, page: 1, clubId: clubId);
    switch (result) {
      case Success(:final value):
        emit(state.copyWith(
          status: EventsStatus.success,
          events: value.items,
          page: 1,
          hasMore: value.hasMore,
          isFetchingMore: false,
        ));
      case Err(:final failure):
        emit(state.copyWith(status: EventsStatus.error, failure: failure));
    }
  }

  Future<void> _onNextPage(
    EventsNextPageRequested event,
    Emitter<EventsState> emit,
  ) async {
    if (state.status != EventsStatus.success ||
        !state.hasMore ||
        state.isFetchingMore) {
      return;
    }
    emit(state.copyWith(isFetchingMore: true));
    final result = state.clubId == null
        ? await _repository.getEvents(query: state.query, page: state.page + 1)
        : await _repository.getEvents(
            query: state.query,
            page: state.page + 1,
            clubId: state.clubId,
          );
    switch (result) {
      case Success(:final value):
        emit(state.copyWith(
          events: [...state.events, ...value.items],
          page: value.page,
          hasMore: value.hasMore,
          isFetchingMore: false,
        ));
      case Err():
        // L’échec d’une page suivante ne remplace pas la liste déjà affichée.
        emit(state.copyWith(isFetchingMore: false));
    }
  }
}
