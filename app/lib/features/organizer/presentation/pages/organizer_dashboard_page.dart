import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/gradient_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../auth/domain/entities/user.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../events/domain/entities/event.dart';
import '../bloc/organizer_bloc.dart';

class OrganizerDashboardPage extends StatelessWidget {
  const OrganizerDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<OrganizerBloc>()..add(const OrganizerDashboardStarted()),
      child: const _DashboardView(),
    );
  }
}

class _DashboardView extends StatelessWidget {
  const _DashboardView();

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthBloc b) => b.state.user);
    final isAdmin = user?.role == UserRole.admin;

    return Scaffold(
      body: BlocBuilder<OrganizerBloc, OrganizerState>(
        builder: (context, state) {
          return RefreshIndicator(
            onRefresh: () async => context
                .read<OrganizerBloc>()
                .add(const OrganizerDashboardStarted()),
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                GradientHeader(
                    child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAdmin
                                  ? 'Tableau de bord général'
                                  : 'Mes statistiques',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isAdmin
                                  ? 'Vue globale de tous les clubs & événements'
                                  : 'Statistiques de vos propres événements',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Vue Participant',
                        icon: const Icon(Icons.explore_outlined,
                            color: Colors.white),
                        onPressed: () => context.go('/events'),
                      ),
                      if (isAdmin)
                        IconButton(
                          tooltip: 'Utilisateurs',
                          icon: const Icon(Icons.admin_panel_settings_outlined,
                              color: Colors.white),
                          onPressed: () => context.push('/admin/users'),
                        ),
                    ],
                  ),
                ),
                if (state.status == OrganizerLoadStatus.loading)
                  const Padding(
                    padding: EdgeInsets.all(48),
                    child: LoadingView(),
                  )
                else if (state.status == OrganizerLoadStatus.error)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: ErrorView(
                      message: state.failure?.message ?? 'Erreur de chargement',
                      onRetry: () => context
                          .read<OrganizerBloc>()
                          .add(const OrganizerDashboardStarted()),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 1.55,
                          children: [
                            _KpiCard(
                              icon: Icons.event_note_rounded,
                              color: AppColors.primaryPurple,
                              value: '${state.totalEvents}',
                              label: 'Événements',
                            ),
                            _KpiCard(
                              icon: Icons.confirmation_number_rounded,
                              color: AppColors.successGreen,
                              value: '${state.totalRegistered}',
                              label: 'Billets confirmés',
                            ),
                            _KpiCard(
                              icon: Icons.hourglass_top_rounded,
                              color: AppColors.warningAmber,
                              value: '${state.totalWaitlisted}',
                              label: 'Liste d’attente',
                            ),
                            _KpiCard(
                              icon: Icons.qr_code_scanner_rounded,
                              color: const Color(0xFF0284C7),
                              value: '${state.totalCheckedIn}',
                              label: 'Check-ins validés',
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Inscriptions & Présences',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          context.go('/organizer/events'),
                                      child: const Text('Gérer →'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  height: 150,
                                  child: state.events.isEmpty
                                      ? const Center(
                                          child: Text(
                                            'Créez un événement pour voir les graphiques.',
                                            style: TextStyle(
                                                color: AppColors.textMuted),
                                          ),
                                        )
                                      : _EventsChart(
                                          events: state.events.take(6).toList(),
                                          statsByEvent: state.statsByEvent,
                                        ),
                                ),
                                const SizedBox(height: 8),
                                const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    _LegendDot(
                                        color: AppColors.primaryPurple,
                                        label: 'Confirmés'),
                                    SizedBox(width: 16),
                                    _LegendDot(
                                        color: AppColors.successGreen,
                                        label: 'Check-ins'),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            FilledButton.icon(
                              onPressed: () async {
                                await context.push('/organizer/events/new');
                                if (context.mounted) {
                                  context
                                      .read<OrganizerBloc>()
                                      .add(const OrganizerDashboardStarted());
                                }
                              },
                              icon: const Icon(Icons.add),
                              label: const Text('Créer un événement'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => context.go('/clubs'),
                              icon: const Icon(Icons.groups_outlined),
                              label: const Text('Gérer les clubs'),
                            ),
                            if (isAdmin)
                              OutlinedButton.icon(
                                onPressed: () => context.push('/admin/users'),
                                icon: const Icon(
                                    Icons.admin_panel_settings_outlined),
                                label: const Text('Utilisateurs & Demandes'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Événements récents',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (state.events.isEmpty)
                          const EmptyView(
                              message: 'Aucun événement géré pour le moment.')
                        else
                          ...state.events.take(5).map((e) {
                            final st = state.statsByEvent[e.id];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                title: Text(e.title,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                                subtitle: Text(
                                  '${formatEventDate(e.startsAt)} • ${st?.registered ?? e.confirmedCount ?? 0} inscrit(s)',
                                ),
                                trailing: _StatusPill(e.status),
                                onTap: () async {
                                  await context
                                      .push('/organizer/events/${e.id}');
                                  if (context.mounted) {
                                    context.read<OrganizerBloc>().add(
                                        const OrganizerDashboardStarted());
                                  }
                                },
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: color, size: 22),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
                Text(
                  label,
                  style:
                      const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill(this.status);

  final EventStatus status;

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch (status) {
      EventStatus.draft => ('Brouillon', AppColors.warningAmber),
      EventStatus.published => ('Publié', AppColors.successGreen),
      EventStatus.cancelled => ('Annulé', AppColors.dangerRed),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style:
            TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 11),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
      ],
    );
  }
}

class _EventsChart extends StatelessWidget {
  const _EventsChart({
    required this.events,
    required this.statsByEvent,
  });

  final List<Event> events;
  final Map<String, EventStats> statsByEvent;

  @override
  Widget build(BuildContext context) {
    var maxVal = 1;
    for (final e in events) {
      final st = statsByEvent[e.id];
      final reg = st?.registered ?? e.confirmedCount ?? 0;
      if (reg > maxVal) maxVal = reg;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: events.map((e) {
        final st = statsByEvent[e.id];
        final reg = st?.registered ?? e.confirmedCount ?? 0;
        final chk = st?.checkedIn ?? 0;
        final regFrac = (reg / maxVal).clamp(0.05, 1.0);
        final chkFrac = (chk / maxVal).clamp(0.0, 1.0);

        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          width: 12,
                          height: 100 * regFrac,
                          decoration: BoxDecoration(
                            color: AppColors.primaryPurple,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          width: 12,
                          height: 100 * chkFrac,
                          decoration: BoxDecoration(
                            color: AppColors.successGreen,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  e.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(fontSize: 10, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
