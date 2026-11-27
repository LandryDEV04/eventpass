import 'package:get_it/get_it.dart';

import '../config/app_mode.dart';
import '../fake/fake_campus_store.dart';
import '../network/api_client.dart';
import '../network/session_events.dart';
import '../pagination/paged_result.dart';
import '../storage/local_prefs.dart';
import '../storage/token_storage.dart';
import '../../features/admin/data/repositories/admin_users_repository_impl.dart';
import '../../features/auth/data/datasources/auth_remote_data_source.dart';
import '../../features/auth/data/datasources/auth_remote_data_source_impl.dart';
import '../../features/auth/data/datasources/fake_auth_remote_data_source.dart';
import '../../features/auth/data/models/user_model.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/entities/user.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/checkins/data/repositories/checkins_repository_impl.dart';
import '../../features/checkins/domain/entities/checkin.dart';
import '../../features/checkins/domain/repositories/checkins_repository.dart';
import '../../features/checkins/presentation/bloc/scanner_bloc.dart';
import '../../features/clubs/data/datasources/clubs_remote_data_source.dart';
import '../../features/clubs/data/datasources/clubs_remote_data_source_impl.dart';
import '../../features/clubs/data/datasources/fake_clubs_remote_data_source.dart';
import '../../features/clubs/data/models/club_model.dart';
import '../../features/clubs/data/repositories/clubs_repository_impl.dart';
import '../../features/clubs/domain/repositories/clubs_repository.dart';
import '../../features/clubs/presentation/bloc/clubs_bloc.dart';
import '../../features/events/data/datasources/events_remote_data_source.dart';
import '../../features/events/data/datasources/events_remote_data_source_impl.dart';
import '../../features/events/data/datasources/fake_events_remote_data_source.dart';
import '../../features/events/data/models/event_model.dart';
import '../../features/events/data/repositories/events_repository_impl.dart';
import '../../features/events/domain/entities/event.dart';
import '../../features/events/domain/repositories/events_repository.dart';
import '../../features/events/presentation/bloc/events_bloc.dart';
import '../../features/organizer/presentation/bloc/organizer_bloc.dart';
import '../../features/tickets/data/datasources/fake_tickets_remote_data_source.dart';
import '../../features/tickets/data/datasources/tickets_remote_data_source.dart';
import '../../features/tickets/data/datasources/tickets_remote_data_source_impl.dart';
import '../../features/tickets/data/repositories/tickets_repository_impl.dart';
import '../../features/tickets/domain/entities/ticket.dart';
import '../../features/tickets/domain/repositories/tickets_repository.dart';
import '../../features/tickets/presentation/bloc/tickets_bloc.dart';

final sl = GetIt.instance;

/// Racine de composition unique (exigence F4).
/// Supporte `--dart-define=USE_FAKE=true` et le basculement à chaud via [AppModeController].
Future<void> configureDependencies() async {
  sl.registerLazySingleton<AppModeController>(AppModeController.new);
  sl.registerLazySingleton<TokenStorage>(SecureTokenStorage.new);
  sl.registerLazySingleton<LocalPrefs>(SharedPrefsLocalStore.new);
  sl.registerLazySingleton<SessionEvents>(SessionEvents.new);
  sl.registerLazySingleton<ApiClient>(
    () => ApiClient(tokenStorage: sl(), sessionEvents: sl()),
  );
  sl.registerLazySingleton<FakeCampusStore>(FakeCampusStore.new);

  final dio = sl<ApiClient>().dio;

  sl.registerLazySingleton<AuthRemoteDataSource>(
    () => _SwitchAuthDataSource(
      sl(),
      AuthRemoteDataSourceImpl(dio, sl()),
      FakeAuthRemoteDataSource(sl()),
    ),
  );
  sl.registerLazySingleton<ClubsRemoteDataSource>(
    () => _SwitchClubsDataSource(
      sl(),
      ClubsRemoteDataSourceImpl(dio),
      FakeClubsRemoteDataSource(sl()),
    ),
  );
  sl.registerLazySingleton<EventsRemoteDataSource>(
    () => _SwitchEventsDataSource(
      sl(),
      EventsRemoteDataSourceImpl(dio),
      FakeEventsRemoteDataSource(sl()),
    ),
  );
  sl.registerLazySingleton<TicketsRemoteDataSource>(
    () => _SwitchTicketsDataSource(
      sl(),
      TicketsRemoteDataSourceImpl(dio),
      FakeTicketsRemoteDataSource(sl()),
    ),
  );
  sl.registerLazySingleton<CheckInsRemoteDataSource>(
    () => _SwitchCheckInsDataSource(
      sl(),
      CheckInsRemoteDataSourceImpl(dio),
      FakeCheckInsRemoteDataSource(sl()),
    ),
  );
  sl.registerLazySingleton<AdminUsersRemoteDataSource>(
    () => _SwitchAdminUsersDataSource(
      sl(),
      AdminUsersRemoteDataSourceImpl(dio),
      FakeAdminUsersRemoteDataSource(sl()),
    ),
  );

  // Repositories
  sl.registerLazySingleton<AuthRepository>(() => AuthRepositoryImpl(sl()));
  sl.registerLazySingleton<ClubsRepository>(() => ClubsRepositoryImpl(sl()));
  sl.registerLazySingleton<EventsRepository>(() => EventsRepositoryImpl(sl()));
  sl.registerLazySingleton<TicketsRepository>(
      () => TicketsRepositoryImpl(sl()));
  sl.registerLazySingleton<CheckInsRepository>(
      () => CheckInsRepositoryImpl(sl()));
  sl.registerLazySingleton<AdminUsersRepository>(
      () => AdminUsersRepositoryImpl(sl()));

  // Blocs
  sl.registerLazySingleton<AuthBloc>(
    () => AuthBloc(sl(), sessionExpired: sl<SessionEvents>().expired),
  );
  sl.registerFactory<EventsBloc>(() => EventsBloc(sl()));
  sl.registerFactory<ClubsBloc>(() => ClubsBloc(sl()));
  sl.registerFactory<TicketsBloc>(() => TicketsBloc(sl()));
  sl.registerFactory<OrganizerBloc>(() => OrganizerBloc(sl(), sl(), sl()));
  sl.registerFactory<ScannerBloc>(() => ScannerBloc(sl(), sl(), sl()));
}

class _SwitchAuthDataSource implements AuthRemoteDataSource {
  _SwitchAuthDataSource(this._mode, this._real, this._fake);
  final AppModeController _mode;
  final AuthRemoteDataSource _real;
  final AuthRemoteDataSource _fake;
  AuthRemoteDataSource get _active => _mode.useFake ? _fake : _real;

  @override
  Future<UserModel?> currentUser() => _active.currentUser();
  @override
  Future<UserModel> login({required String email, required String password}) =>
      _active.login(email: email, password: password);
  @override
  Future<void> logout() => _active.logout();
  @override
  Future<UserModel> register({
    required String name,
    required String email,
    required String password,
    UserRole? requestedRole,
  }) =>
      _active.register(
          name: name,
          email: email,
          password: password,
          requestedRole: requestedRole);
}

class _SwitchClubsDataSource implements ClubsRemoteDataSource {
  _SwitchClubsDataSource(this._mode, this._real, this._fake);
  final AppModeController _mode;
  final ClubsRemoteDataSource _real;
  final ClubsRemoteDataSource _fake;
  ClubsRemoteDataSource get _active => _mode.useFake ? _fake : _real;

  @override
  Future<ClubModel> createClub(
          {required String name, required String description}) =>
      _active.createClub(name: name, description: description);
  @override
  Future<PagedResult<ClubModel>> getClubs(
          {required String query, required int page, required int limit}) =>
      _active.getClubs(query: query, page: page, limit: limit);
}

class _SwitchEventsDataSource implements EventsRemoteDataSource {
  _SwitchEventsDataSource(this._mode, this._real, this._fake);
  final AppModeController _mode;
  final EventsRemoteDataSource _real;
  final EventsRemoteDataSource _fake;
  EventsRemoteDataSource get _active => _mode.useFake ? _fake : _real;

  @override
  Future<EventModel> addStaff(String eventId, String email) =>
      _active.addStaff(eventId, email);
  @override
  Future<EventModel> cancelEvent(String id) => _active.cancelEvent(id);
  @override
  Future<EventModel> createEvent({
    required String clubId,
    required String title,
    required String description,
    required String location,
    required DateTime startsAt,
    required DateTime endsAt,
    int? capacity,
  }) =>
      _active.createEvent(
        clubId: clubId,
        title: title,
        description: description,
        location: location,
        startsAt: startsAt,
        endsAt: endsAt,
        capacity: capacity,
      );
  @override
  Future<EventModel> getEvent(String id) => _active.getEvent(id);
  @override
  Future<EventStatsModel> getEventStats(String id) => _active.getEventStats(id);
  @override
  Future<PagedResult<EventModel>> getEvents({
    required String query,
    required int page,
    required int limit,
    String scope = 'public',
    String? clubId,
    EventStatus? status,
    bool includePast = false,
  }) =>
      _active.getEvents(
        query: query,
        page: page,
        limit: limit,
        scope: scope,
        clubId: clubId,
        status: status,
        includePast: includePast,
      );
  @override
  Future<EventModel> publishEvent(String id) => _active.publishEvent(id);
  @override
  Future<EventModel> removeStaff(String eventId, String userId) =>
      _active.removeStaff(eventId, userId);
  @override
  Future<EventModel> updateEvent(
    String id, {
    String? title,
    String? description,
    String? location,
    DateTime? startsAt,
    DateTime? endsAt,
    int? capacity,
    bool updateCapacity = false,
  }) =>
      _active.updateEvent(
        id,
        title: title,
        description: description,
        location: location,
        startsAt: startsAt,
        endsAt: endsAt,
        capacity: capacity,
        updateCapacity: updateCapacity,
      );
}

class _SwitchTicketsDataSource implements TicketsRemoteDataSource {
  _SwitchTicketsDataSource(this._mode, this._real, this._fake);
  final AppModeController _mode;
  final TicketsRemoteDataSource _real;
  final TicketsRemoteDataSource _fake;
  TicketsRemoteDataSource get _active => _mode.useFake ? _fake : _real;

  @override
  Future<Ticket> cancelTicket(String ticketId) =>
      _active.cancelTicket(ticketId);
  @override
  Future<PagedResult<Ticket>> getEventTickets(
    String eventId, {
    TicketStatus? status,
    required int page,
    required int limit,
  }) =>
      _active.getEventTickets(eventId,
          status: status, page: page, limit: limit);
  @override
  Future<PagedResult<Ticket>> getMyTickets({
    TicketStatus? status,
    required int page,
    required int limit,
  }) =>
      _active.getMyTickets(status: status, page: page, limit: limit);
  @override
  Future<Ticket> getTicket(String ticketId) => _active.getTicket(ticketId);
  @override
  Future<Ticket> registerForEvent(String eventId) =>
      _active.registerForEvent(eventId);
}

class _SwitchCheckInsDataSource implements CheckInsRemoteDataSource {
  _SwitchCheckInsDataSource(this._mode, this._real, this._fake);
  final AppModeController _mode;
  final CheckInsRemoteDataSource _real;
  final CheckInsRemoteDataSource _fake;
  CheckInsRemoteDataSource get _active => _mode.useFake ? _fake : _real;

  @override
  Future<PagedResult<CheckInRecord>> getEventCheckIns(
    String eventId, {
    required int page,
    required int limit,
  }) =>
      _active.getEventCheckIns(eventId, page: page, limit: limit);
  @override
  Future<ScanSuccessResult> scanOnline(String payload) =>
      _active.scanOnline(payload);
  @override
  Future<List<SyncScanItemResult>> syncOfflineScans(
    String eventId,
    List<OfflineScanEntry> scans,
  ) =>
      _active.syncOfflineScans(eventId, scans);
}

class _SwitchAdminUsersDataSource implements AdminUsersRemoteDataSource {
  _SwitchAdminUsersDataSource(this._mode, this._real, this._fake);
  final AppModeController _mode;
  final AdminUsersRemoteDataSource _real;
  final AdminUsersRemoteDataSource _fake;
  AdminUsersRemoteDataSource get _active => _mode.useFake ? _fake : _real;

  @override
  Future<PagedResult<UserModel>> getUsers({
    UserRole? role,
    bool pendingOnly = false,
    required int page,
    required int limit,
  }) =>
      _active.getUsers(
        role: role,
        pendingOnly: pendingOnly,
        page: page,
        limit: limit,
      );
  @override
  Future<UserModel> updateUser(
    String id, {
    UserRole? role,
    bool clearRequestedRole = false,
    bool? isActive,
  }) =>
      _active.updateUser(
        id,
        role: role,
        clearRequestedRole: clearRequestedRole,
        isActive: isActive,
      );
}
