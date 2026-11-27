import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:stream_transform/stream_transform.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/club.dart';
import '../../domain/repositories/clubs_repository.dart';

sealed class ClubsEvent extends Equatable {
  const ClubsEvent();

  @override
  List<Object?> get props => [];
}

final class ClubsStarted extends ClubsEvent {
  const ClubsStarted();
}

final class ClubsSearchChanged extends ClubsEvent {
  const ClubsSearchChanged(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

final class ClubCreateRequested extends ClubsEvent {
  const ClubCreateRequested({required this.name, this.description = ''});

  final String name;
  final String description;

  @override
  List<Object?> get props => [name, description];
}

enum ClubsStatus { initial, loading, success, error }

final class ClubsState extends Equatable {
  const ClubsState({
    this.status = ClubsStatus.initial,
    this.clubs = const [],
    this.query = '',
    this.isSubmitting = false,
    this.failure,
    this.actionMessage,
  });

  final ClubsStatus status;
  final List<Club> clubs;
  final String query;
  final bool isSubmitting;
  final Failure? failure;
  final String? actionMessage;

  ClubsState copyWith({
    ClubsStatus? status,
    List<Club>? clubs,
    String? query,
    bool? isSubmitting,
    Failure? failure,
    bool clearFailure = false,
    String? actionMessage,
    bool clearActionMessage = false,
  }) {
    return ClubsState(
      status: status ?? this.status,
      clubs: clubs ?? this.clubs,
      query: query ?? this.query,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      failure: clearFailure ? null : (failure ?? this.failure),
      actionMessage:
          clearActionMessage ? null : (actionMessage ?? this.actionMessage),
    );
  }

  @override
  List<Object?> get props =>
      [status, clubs, query, isSubmitting, failure, actionMessage];
}

EventTransformer<E> _debounceRestartable<E>(Duration duration) {
  return (events, mapper) =>
      restartable<E>().call(events.debounce(duration), mapper);
}

class ClubsBloc extends Bloc<ClubsEvent, ClubsState> {
  ClubsBloc(this._repository) : super(const ClubsState()) {
    on<ClubsStarted>((_, emit) => _load(emit, query: state.query),
        transformer: restartable());
    on<ClubsSearchChanged>(
      (e, emit) => _load(emit, query: e.query.trim()),
      transformer: _debounceRestartable(const Duration(milliseconds: 300)),
    );
    on<ClubCreateRequested>(_onCreate, transformer: droppable());
  }

  final ClubsRepository _repository;

  Future<void> _load(Emitter<ClubsState> emit, {required String query}) async {
    emit(state.copyWith(
      status: ClubsStatus.loading,
      query: query,
      clearFailure: true,
      clearActionMessage: true,
    ));
    final result = await _repository.getClubs(query: query, limit: 50);
    switch (result) {
      case Success(:final value):
        emit(state.copyWith(status: ClubsStatus.success, clubs: value.items));
      case Err(:final failure):
        emit(state.copyWith(status: ClubsStatus.error, failure: failure));
    }
  }

  Future<void> _onCreate(
    ClubCreateRequested event,
    Emitter<ClubsState> emit,
  ) async {
    emit(state.copyWith(
      isSubmitting: true,
      clearFailure: true,
      clearActionMessage: true,
    ));
    final result = await _repository.createClub(
      name: event.name,
      description: event.description,
    );
    switch (result) {
      case Success(:final value):
        emit(state.copyWith(
          isSubmitting: false,
          clubs: [value, ...state.clubs],
          actionMessage: 'Club « ${value.name} » créé avec succès.',
        ));
      case Err(:final failure):
        emit(state.copyWith(isSubmitting: false, failure: failure));
    }
  }
}
