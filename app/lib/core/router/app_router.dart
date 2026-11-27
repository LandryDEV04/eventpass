import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/pages/admin_users_page.dart';
import '../../features/auth/domain/entities/user.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/profile_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/checkins/presentation/pages/scanner_page.dart';
import '../../features/clubs/presentation/pages/clubs_page.dart';
import '../../features/events/domain/entities/event.dart';
import '../../features/events/presentation/pages/event_detail_page.dart';
import '../../features/events/presentation/pages/events_page.dart';
import '../../features/organizer/presentation/pages/event_form_page.dart';
import '../../features/organizer/presentation/pages/organizer_dashboard_page.dart';
import '../../features/organizer/presentation/pages/organizer_event_detail_page.dart';
import '../../features/organizer/presentation/pages/organizer_events_page.dart';
import '../../features/tickets/presentation/pages/my_tickets_page.dart';
import '../../features/tickets/presentation/pages/notifications_page.dart';
import '../widgets/app_shell.dart';

/// Navigation déclarative + garde pilotée par l’état d’authentification (F5).
GoRouter createRouter(AuthBloc authBloc) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: _BlocRefresh(authBloc.stream),
    redirect: (context, state) {
      final location = state.matchedLocation;
      final isAuthRoute = location == '/login' || location == '/register';

      switch (authBloc.state.status) {
        case AuthStatus.unknown:
          return location == '/splash' ? null : '/splash';
        case AuthStatus.unauthenticated:
          return isAuthRoute ? null : '/login';
        case AuthStatus.authenticated:
          final role = authBloc.state.user?.role;
          if (isAuthRoute || location == '/splash') {
            return switch (role) {
              UserRole.organizer || UserRole.admin => '/organizer/dashboard',
              UserRole.staff => '/scanner',
              _ => '/events',
            };
          }
          if (location == '/scanner' &&
              role != UserRole.staff &&
              role != UserRole.admin) {
            return role == UserRole.organizer
                ? '/organizer/dashboard'
                : '/events';
          }
          return null;
      }
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterPage()),
      ShellRoute(
        builder: (context, state, child) => AppShell(
          location: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/events',
            builder: (_, state) => EventsPage(
              initialClubId: state.uri.queryParameters['clubId'],
            ),
          ),
          GoRoute(
            path: '/tickets',
            builder: (_, __) => const MyTicketsPage(),
          ),
          GoRoute(
            path: '/clubs',
            builder: (_, __) => const ClubsPage(),
          ),
          GoRoute(
            path: '/notifications',
            builder: (_, __) => const NotificationsPage(),
          ),
          GoRoute(
            path: '/profile',
            builder: (_, __) => const ProfilePage(),
          ),
          GoRoute(
            path: '/organizer/dashboard',
            builder: (_, __) => const OrganizerDashboardPage(),
          ),
          GoRoute(
            path: '/organizer/events',
            builder: (_, __) => const OrganizerEventsPage(),
          ),
        ],
      ),
      GoRoute(
        path: '/events/:id',
        builder: (_, state) => EventDetailPage(
          eventId: state.pathParameters['id']!,
          initialEvent: state.extra is Event ? state.extra! as Event : null,
        ),
      ),
      GoRoute(
        path: '/organizer/events/new',
        builder: (_, __) => const EventFormPage(),
      ),
      GoRoute(
        path: '/organizer/events/:id/edit',
        builder: (_, state) => EventFormPage(
          existingEvent: state.extra is Event ? state.extra! as Event : null,
        ),
      ),
      GoRoute(
        path: '/organizer/events/:id',
        builder: (_, state) => OrganizerEventDetailPage(
          eventId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/scanner',
        builder: (_, __) => const ScannerPage(),
      ),
      GoRoute(
        path: '/admin/users',
        builder: (_, __) => const AdminUsersPage(),
      ),
    ],
  );
}

/// Relance l’évaluation de `redirect` à chaque changement d’état du bloc.
class _BlocRefresh extends ChangeNotifier {
  _BlocRefresh(Stream<dynamic> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
