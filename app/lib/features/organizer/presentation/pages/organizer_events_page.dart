import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/event_artwork.dart';
import '../../../../core/widgets/gradient_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../events/domain/entities/event.dart';
import '../bloc/organizer_bloc.dart';

class OrganizerEventsPage extends StatelessWidget {
  const OrganizerEventsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<OrganizerBloc>()..add(const OrganizerDashboardStarted()),
      child: const _OrganizerEventsView(),
    );
  }
}

class _OrganizerEventsView extends StatelessWidget {
  const _OrganizerEventsView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<OrganizerBloc, OrganizerState>(
      listener: (context, state) {
        if (state.actionMessage != null) {
          showAppSnackBar(context, state.actionMessage!);
        } else if (state.failure != null &&
            state.status == OrganizerLoadStatus.success) {
          showAppSnackBar(context, state.failure!.message, isError: true);
        }
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Mes événements',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: () async {
                    await context.push('/organizer/events/new');
                    if (context.mounted) {
                      context.read<OrganizerBloc>().add(
                          OrganizerDashboardStarted(
                              statusFilter: state.statusFilter));
                    }
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Créer'),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'Tous',
                      selected: state.statusFilter == null,
                      onTap: () => context
                          .read<OrganizerBloc>()
                          .add(const OrganizerDashboardStarted()),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Brouillons',
                      selected: state.statusFilter == EventStatus.draft,
                      onTap: () => context.read<OrganizerBloc>().add(
                          const OrganizerDashboardStarted(
                              statusFilter: EventStatus.draft)),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Publiés',
                      selected: state.statusFilter == EventStatus.published,
                      onTap: () => context.read<OrganizerBloc>().add(
                          const OrganizerDashboardStarted(
                              statusFilter: EventStatus.published)),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Annulés',
                      selected: state.statusFilter == EventStatus.cancelled,
                      onTap: () => context.read<OrganizerBloc>().add(
                          const OrganizerDashboardStarted(
                              statusFilter: EventStatus.cancelled)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: switch (state.status) {
                  OrganizerLoadStatus.initial ||
                  OrganizerLoadStatus.loading =>
                    const LoadingView(),
                  OrganizerLoadStatus.error => ErrorView(
                      message: state.failure?.message ?? 'Erreur de chargement',
                      onRetry: () => context.read<OrganizerBloc>().add(
                          OrganizerDashboardStarted(
                              statusFilter: state.statusFilter)),
                    ),
                  OrganizerLoadStatus.success when state.events.isEmpty =>
                    const EmptyView(
                        message: 'Aucun événement dans cette catégorie.'),
                  OrganizerLoadStatus.success => RefreshIndicator(
                      onRefresh: () async => context.read<OrganizerBloc>().add(
                          OrganizerDashboardStarted(
                              statusFilter: state.statusFilter)),
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: state.events.length,
                        itemBuilder: (context, index) {
                          final event = state.events[index];
                          final stats = state.statsByEvent[event.id];
                          return _ManagedEventCard(
                            event: event,
                            stats: stats,
                            onOpenDetail: () async {
                              await context
                                  .push('/organizer/events/${event.id}');
                              if (context.mounted) {
                                context.read<OrganizerBloc>().add(
                                    OrganizerDashboardStarted(
                                        statusFilter: state.statusFilter));
                              }
                            },
                            onEdit: () async {
                              await context.push(
                                '/organizer/events/${event.id}/edit',
                                extra: event,
                              );
                              if (context.mounted) {
                                context.read<OrganizerBloc>().add(
                                    OrganizerDashboardStarted(
                                        statusFilter: state.statusFilter));
                              }
                            },
                            onPublish: () => context
                                .read<OrganizerBloc>()
                                .add(OrganizerEventPublished(event.id)),
                            onCancel: () =>
                                _confirmCancel(context, event),
                          );
                        },
                      ),
                    ),
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmCancel(BuildContext context, Event event) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Annuler l’événement ?'),
        content: Text(
          'Tous les billets de « ${event.title} » seront annulés et les inscriptions fermées.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Retour'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirmer l’annulation'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      context.read<OrganizerBloc>().add(OrganizerEventCancelled(event.id));
    }
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.primaryPurple,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.textDark,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _ManagedEventCard extends StatelessWidget {
  const _ManagedEventCard({
    required this.event,
    this.stats,
    required this.onOpenDetail,
    required this.onEdit,
    required this.onPublish,
    required this.onCancel,
  });

  final Event event;
  final EventStats? stats;
  final VoidCallback onOpenDetail;
  final VoidCallback onEdit;
  final VoidCallback onPublish;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final (statusLabel, statusColor) = switch (event.status) {
      EventStatus.draft => ('Brouillon', AppColors.warningAmber),
      EventStatus.published => ('Publié', AppColors.successGreen),
      EventStatus.cancelled => ('Annulé', AppColors.dangerRed),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onOpenDetail,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              EventCoverImage(
                title: event.title,
                width: 56,
                height: 56,
                borderRadius: BorderRadius.circular(12),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${formatEventDate(event.startsAt)} • ${event.location}',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              color: statusColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${stats?.registered ?? event.confirmedCount ?? 0} inscrit(s)',
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  switch (value) {
                    case 'detail':
                      onOpenDetail();
                    case 'edit':
                      onEdit();
                    case 'publish':
                      onPublish();
                    case 'cancel':
                      onCancel();
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                      value: 'detail', child: Text('Stats & Participants')),
                  if (!event.isCancelled)
                    const PopupMenuItem(
                        value: 'edit', child: Text('Modifier')),
                  if (event.isDraft)
                    const PopupMenuItem(
                        value: 'publish', child: Text('Publier')),
                  if (!event.isCancelled)
                    const PopupMenuItem(
                      value: 'cancel',
                      child: Text('Annuler l’événement',
                          style: TextStyle(color: AppColors.dangerRed)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
