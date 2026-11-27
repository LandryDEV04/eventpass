part of 'events_bloc.dart';

enum EventsStatus { initial, loading, success, error }

final class EventsState extends Equatable {
  const EventsState({
    this.status = EventsStatus.initial,
    this.events = const [],
    this.query = '',
    this.clubId,
    this.page = 1,
    this.hasMore = false,
    this.isFetchingMore = false,
    this.failure,
  });

  final EventsStatus status;
  final List<Event> events;
  final String query;
  final String? clubId;
  final int page;
  final bool hasMore;
  final bool isFetchingMore;
  final Failure? failure;

  EventsState copyWith({
    EventsStatus? status,
    List<Event>? events,
    String? query,
    String? clubId,
    bool clearClubId = false,
    int? page,
    bool? hasMore,
    bool? isFetchingMore,
    Failure? failure,
    bool clearFailure = false,
  }) {
    return EventsState(
      status: status ?? this.status,
      events: events ?? this.events,
      query: query ?? this.query,
      clubId: clearClubId ? null : (clubId ?? this.clubId),
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      isFetchingMore: isFetchingMore ?? this.isFetchingMore,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }

  @override
  List<Object?> get props => [
        status,
        events,
        query,
        clubId,
        page,
        hasMore,
        isFetchingMore,
        failure,
      ];
}
