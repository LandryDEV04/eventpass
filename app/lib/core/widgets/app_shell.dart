import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/domain/entities/user.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../theme/app_theme.dart';

/// Barre de navigation principale adaptée au rôle et à la section courante.
class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.location,
    required this.child,
  });

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthBloc b) => b.state.user);
    final isOrganizerArea = location.startsWith('/organizer');

    if (isOrganizerArea &&
        (user?.role == UserRole.organizer || user?.role == UserRole.admin)) {
      return _OrganizerShell(
        location: location,
        isAdmin: user?.role == UserRole.admin,
        child: child,
      );
    }

    return _ParticipantShell(
      location: location,
      user: user,
      child: child,
    );
  }
}

class _ParticipantShell extends StatelessWidget {
  const _ParticipantShell({
    required this.location,
    required this.user,
    required this.child,
  });

  final String location;
  final User? user;
  final Widget child;

  int get _selectedIndex {
    if (location.startsWith('/tickets')) return 1;
    if (location.startsWith('/clubs')) return 2;
    if (location.startsWith('/notifications')) return 3;
    if (location.startsWith('/profile')) return 4;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final canScan =
        user?.role == UserRole.staff || user?.role == UserRole.admin;

    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        backgroundColor: Colors.white,
        indicatorColor: AppColors.primaryPurple.withValues(alpha: 0.14),
        onDestinationSelected: (index) {
          switch (index) {
            case 0:
              context.go('/events');
            case 1:
              context.go('/tickets');
            case 2:
              if (canScan) {
                context.go('/scanner');
              } else {
                context.go('/clubs');
              }
            case 3:
              context.go('/notifications');
            case 4:
              context.go('/profile');
          }
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: AppColors.primaryPurple),
            label: 'Accueil',
          ),
          const NavigationDestination(
            icon: Icon(Icons.confirmation_number_outlined),
            selectedIcon: Icon(Icons.confirmation_number,
                color: AppColors.primaryPurple),
            label: 'Mes billets',
          ),
          NavigationDestination(
            icon: CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primaryPurple,
              child: Icon(
                canScan ? Icons.qr_code_scanner : Icons.grid_view_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            label: canScan ? 'Scanner' : 'Clubs',
          ),
          const NavigationDestination(
            icon: Icon(Icons.notifications_outlined),
            selectedIcon:
                Icon(Icons.notifications, color: AppColors.primaryPurple),
            label: 'Alertes',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: AppColors.primaryPurple),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

class _OrganizerShell extends StatelessWidget {
  const _OrganizerShell({
    required this.location,
    required this.isAdmin,
    required this.child,
  });

  final String location;
  final bool isAdmin;
  final Widget child;

  int get _selectedIndex {
    if (location.startsWith('/organizer/events')) return 1;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        backgroundColor: Colors.white,
        indicatorColor: AppColors.primaryPurple.withValues(alpha: 0.14),
        onDestinationSelected: (index) {
          switch (index) {
            case 0:
              context.go('/organizer/dashboard');
            case 1:
              context.go('/organizer/events');
            case 2:
              if (isAdmin) {
                context.push('/admin/users');
              } else {
                context.go('/clubs');
              }
            case 3:
              context.go('/profile');
          }
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon:
                Icon(Icons.dashboard, color: AppColors.primaryPurple),
            label: 'Tableau',
          ),
          const NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon:
                Icon(Icons.event_note, color: AppColors.primaryPurple),
            label: 'Événements',
          ),
          NavigationDestination(
            icon: Icon(
              isAdmin ? Icons.admin_panel_settings_outlined : Icons.groups_outlined,
            ),
            label: isAdmin ? 'Utilisateurs' : 'Clubs',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
