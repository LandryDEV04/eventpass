import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_mode.dart';
import '../../../../core/config/env.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/gradient_header.dart';
import '../../domain/entities/user.dart';
import '../bloc/auth_bloc.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  String _roleLabel(UserRole role) => switch (role) {
        UserRole.participant => 'Participant',
        UserRole.organizer => 'Organisateur de club',
        UserRole.staff => 'Contrôleur d’entrée',
        UserRole.admin => 'Administrateur',
      };

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthBloc b) => b.state.user);
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final isOrganizerOrAdmin =
        user.role == UserRole.organizer || user.role == UserRole.admin;
    final isScanner =
        user.role == UserRole.staff || user.role == UserRole.admin;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          GradientHeader(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 34,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  child: Text(
                    user.name.isNotEmpty ? user.name[0].toUpperCase() : 'U',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  user.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  user.email,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 10),
                Chip(
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                  label: Text(
                    _roleLabel(user.role),
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                ),
                if (user.requestedRole != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Demande en attente d’accord admin : ${_roleLabel(user.requestedRole!)}',
                    style: const TextStyle(
                        color: Color(0xFFFDE68A), fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SectionTitle('Espace Participant'),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.event_outlined,
                            color: AppColors.primaryPurple),
                        title: const Text('Découvrir les événements'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.go('/events'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.confirmation_number_outlined,
                            color: AppColors.primaryPurple),
                        title: const Text('Mes billets & codes QR'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.go('/tickets'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.groups_outlined,
                            color: AppColors.primaryPurple),
                        title: const Text('Clubs & Catégories'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.go('/clubs'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.notifications_outlined,
                            color: AppColors.primaryPurple),
                        title: const Text('Alertes & Favoris'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.go('/notifications'),
                      ),
                    ],
                  ),
                ),
                if (isOrganizerOrAdmin || isScanner) ...[
                  const SizedBox(height: 16),
                  const _SectionTitle('Outils professionnels'),
                  Card(
                    child: Column(
                      children: [
                        if (isOrganizerOrAdmin) ...[
                          ListTile(
                            leading: const Icon(Icons.dashboard_outlined,
                                color: AppColors.primaryPurple),
                            title: const Text('Tableau de bord Organisateur'),
                            subtitle: const Text('KPIs, statistiques et gestion'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.go('/organizer/dashboard'),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.edit_calendar_outlined,
                                color: AppColors.primaryPurple),
                            title: const Text('Gérer mes événements'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.go('/organizer/events'),
                          ),
                        ],
                        if (isScanner) ...[
                          if (isOrganizerOrAdmin) const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.qr_code_scanner,
                                color: AppColors.successGreen),
                            title: const Text('Contrôle d’Entrée (Scanner QR)'),
                            subtitle:
                                const Text('Validation en ligne & hors ligne'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.go('/scanner'),
                          ),
                        ],
                        if (user.role == UserRole.admin) ...[
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(
                                Icons.admin_panel_settings_outlined,
                                color: AppColors.warningAmber),
                            title: const Text('Administration des utilisateurs'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.push('/admin/users'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const _SectionTitle('Application'),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.cloud_outlined),
                    title: const Text('Source des données'),
                    subtitle: Text(
                      sl<AppModeController>().useFake
                          ? 'Mode démonstration (données en mémoire)'
                          : 'API : ${Env.apiBaseUrl}',
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.dangerRed,
                  ),
                  icon: const Icon(Icons.logout),
                  label: const Text('Se déconnecter'),
                  onPressed: () =>
                      context.read<AuthBloc>().add(const AuthLogoutRequested()),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 13,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}
