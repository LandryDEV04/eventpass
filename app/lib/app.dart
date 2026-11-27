import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/di/injection.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/clubs/presentation/bloc/clubs_bloc.dart';
import 'features/tickets/presentation/bloc/tickets_bloc.dart';

class EventPassApp extends StatefulWidget {
  const EventPassApp({super.key});

  @override
  State<EventPassApp> createState() => _EventPassAppState();
}

class _EventPassAppState extends State<EventPassApp> {
  late final AuthBloc _authBloc;
  late final ClubsBloc _clubsBloc;
  late final TicketsBloc _ticketsBloc;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _authBloc = sl<AuthBloc>()..add(const AuthStarted());
    _clubsBloc = sl<ClubsBloc>();
    _ticketsBloc = sl<TicketsBloc>();
    _router = createRouter(_authBloc);
  }

  @override
  void dispose() {
    _router.dispose();
    _clubsBloc.close();
    _ticketsBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _authBloc),
        BlocProvider.value(value: _clubsBloc),
        BlocProvider.value(value: _ticketsBloc),
      ],
      child: BlocListener<AuthBloc, AuthState>(
        listenWhen: (prev, curr) => prev.status != curr.status,
        listener: (context, state) {
          if (state.status == AuthStatus.authenticated) {
            _clubsBloc.add(const ClubsStarted());
            _ticketsBloc.add(const TicketsStarted());
          }
        },
        child: MaterialApp.router(
          title: 'EventPass',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          routerConfig: _router,
        ),
      ),
    );
  }
}
