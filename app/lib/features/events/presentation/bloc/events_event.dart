part of 'events_bloc.dart';

sealed class EventsEvent extends Equatable {
  const EventsEvent();

  @override
  List<Object?> get props => [];
}

final class EventsStarted extends EventsEvent {
  const EventsStarted();
}

final class EventsSearchChanged extends EventsEvent {
  const EventsSearchChanged(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

final class EventsClubFilterChanged extends EventsEvent {
  const EventsClubFilterChanged(this.clubId);

  final String? clubId;

  @override
  List<Object?> get props => [clubId];
}

final class EventsNextPageRequested extends EventsEvent {
  const EventsNextPageRequested();
}
