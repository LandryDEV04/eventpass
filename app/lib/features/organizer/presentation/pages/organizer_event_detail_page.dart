import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/gradient_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../events/domain/entities/event.dart';
import '../../../tickets/domain/entities/ticket.dart';
import '../bloc/organizer_bloc.dart';

class OrganizerEventDetailPage extends StatelessWidget {
  const OrganizerEventDetailPage({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          sl<OrganizerBloc>()..add(OrganizerEventDetailsRequested(eventId)),
      child: _OrganizerDetailView(eventId: eventId),
    );
  }
}

class _OrganizerDetailView extends StatefulWidget {
  const _OrganizerDetailView({required this.eventId});

  final String eventId;

  @override
  State<_OrganizerDetailView> createState() => _OrganizerDetailViewState();
}

class _OrganizerDetailViewState extends State<_OrganizerDetailView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _staffEmailCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _staffEmailCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<OrganizerBloc, OrganizerState>(
      listener: (context, state) {
        if (state.actionMessage != null) {
          showAppSnackBar(context, state.actionMessage!);
        } else if (state.failure != null && state.selectedEvent != null) {
          showAppSnackBar(context, state.failure!.message, isError: true);
        }
      },
      builder: (context, state) {
        final event = state.selectedEvent;
        final stats = state.selectedStats;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              event?.title ?? 'Détails de l’événement',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            bottom: TabBar(
              controller: _tabs,
              tabs: const [
                Tab(text: 'Graphiques'),
                Tab(text: 'Participants'),
                Tab(text: 'Staff'),
              ],
            ),
          ),
          body: event == null
              ? (state.failure != null
                  ? ErrorView(
                      message: state.failure!.message,
                      onRetry: () => context.read<OrganizerBloc>().add(
                          OrganizerEventDetailsRequested(widget.eventId)),
                    )
                  : const LoadingView())
              : TabBarView(
                  controller: _tabs,
                  children: [
                    _StatsTab(
                      event: event,
                      stats: stats,
                      isSubmitting: state.isSubmitting,
                      onRefresh: () => context.read<OrganizerBloc>().add(
                          OrganizerEventDetailsRequested(widget.eventId)),
                    ),
                    _ParticipantsTab(tickets: state.selectedTickets),
                    _StaffTab(
                      event: event,
                      emailCtrl: _staffEmailCtrl,
                      isSubmitting: state.isSubmitting,
                      onAddStaff: () {
                        final email = _staffEmailCtrl.text.trim();
                        if (!email.contains('@')) {
                          showAppSnackBar(
                              context, 'Saisissez un e-mail de staff valide.',
                              isError: true);
                          return;
                        }
                        context.read<OrganizerBloc>().add(
                            OrganizerStaffAdded(event.id, email));
                        _staffEmailCtrl.clear();
                      },
                      onRemoveStaff: (userId) => context
                          .read<OrganizerBloc>()
                          .add(OrganizerStaffRemoved(event.id, userId)),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _StatsTab extends StatelessWidget {
  const _StatsTab({
    required this.event,
    required this.stats,
    required this.isSubmitting,
    required this.onRefresh,
  });

  final Event event;
  final EventStats? stats;
  final bool isSubmitting;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(event.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 18)),
                const SizedBox(height: 6),
                Text('${formatEventDate(event.startsAt)} • ${event.location}',
                    style: const TextStyle(color: AppColors.textMuted)),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (event.isDraft)
                      FilledButton.icon(
                        onPressed: isSubmitting
                            ? null
                            : () => context
                                .read<OrganizerBloc>()
                                .add(OrganizerEventPublished(event.id)),
                        icon: const Icon(Icons.publish, size: 18),
                        label: const Text('Publier'),
                      ),
                    if (!event.isCancelled)
                      OutlinedButton.icon(
                        onPressed: () async {
                          await context.push(
                            '/organizer/events/${event.id}/edit',
                            extra: event,
                          );
                          onRefresh();
                        },
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Modifier'),
                      ),
                    if (!event.isCancelled)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.dangerRed,
                          side: const BorderSide(color: AppColors.dangerRed),
                        ),
                        onPressed: isSubmitting
                            ? null
                            : () => context
                                .read<OrganizerBloc>()
                                .add(OrganizerEventCancelled(event.id)),
                        icon: const Icon(Icons.cancel_outlined, size: 18),
                        label: const Text('Annuler'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (s != null) ...[
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.7,
            children: [
              _StatBox(
                label: 'Inscrits confirmés',
                value: '${s.registered}',
                color: AppColors.primaryPurple,
              ),
              _StatBox(
                label: 'Check-ins',
                value: '${s.checkedIn}',
                color: AppColors.successGreen,
              ),
              _StatBox(
                label: 'Liste d’attente',
                value: '${s.waitlisted}',
                color: AppColors.warningAmber,
              ),
              _StatBox(
                label: 'Taux de présence',
                value: '${s.attendanceRate}%',
                color: const Color(0xFF0284C7),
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
                  const Text(
                    'Répartition des billets',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  const SizedBox(height: 12),
                  _ProgressRow(
                    label: 'Validés à l’entrée',
                    value: s.checkedIn,
                    total: s.registered == 0 ? 1 : s.registered,
                    color: AppColors.successGreen,
                  ),
                  const SizedBox(height: 10),
                  _ProgressRow(
                    label: 'Liste d’attente',
                    value: s.waitlisted,
                    total: (s.registered + s.waitlisted) == 0
                        ? 1
                        : (s.registered + s.waitlisted),
                    color: AppColors.warningAmber,
                  ),
                  const SizedBox(height: 10),
                  _ProgressRow(
                    label: 'Annulés',
                    value: s.cancelled,
                    total: (s.registered + s.cancelled) == 0
                        ? 1
                        : (s.registered + s.cancelled),
                    color: AppColors.dangerRed,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              value,
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w800, color: color),
            ),
            Text(label,
                style:
                    const TextStyle(fontSize: 12, color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({
    required this.label,
    required this.value,
    required this.total,
    required this.color,
  });

  final String label;
  final int value;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ratio = (value / total).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 13)),
            Text('$value',
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: ratio,
          minHeight: 8,
          borderRadius: BorderRadius.circular(6),
          color: color,
          backgroundColor: color.withValues(alpha: 0.14),
        ),
      ],
    );
  }
}

class _ParticipantsTab extends StatelessWidget {
  const _ParticipantsTab({required this.tickets});

  final List<Ticket> tickets;

  @override
  Widget build(BuildContext context) {
    if (tickets.isEmpty) {
      return const EmptyView(message: 'Aucun participant inscrit.');
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: tickets.length,
      itemBuilder: (context, index) {
        final t = tickets[index];
        final color = switch (t.status) {
          TicketStatus.confirmed => AppColors.primaryPurple,
          TicketStatus.used => AppColors.successGreen,
          TicketStatus.waitlisted => AppColors.warningAmber,
          TicketStatus.cancelled => AppColors.dangerRed,
        };
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.14),
              child: Icon(Icons.person, color: color),
            ),
            title: Text(t.userName ?? 'Participant'),
            subtitle: Text(t.userEmail ?? t.userId),
            trailing: Text(
              t.status == TicketStatus.waitlisted
                  ? 'Attente #${t.waitlistSeq ?? '?'}'
                  : t.status.name,
              style: TextStyle(
                  color: color, fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ),
        );
      },
    );
  }
}

class _StaffTab extends StatelessWidget {
  const _StaffTab({
    required this.event,
    required this.emailCtrl,
    required this.isSubmitting,
    required this.onAddStaff,
    required this.onRemoveStaff,
  });

  final Event event;
  final TextEditingController emailCtrl;
  final bool isSubmitting;
  final VoidCallback onAddStaff;
  final ValueChanged<String> onRemoveStaff;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Affecter un contrôleur d’entrée',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          hintText: 'staff1@eventpass.test',
                          labelText: 'E-mail du compte staff',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: isSubmitting ? null : onAddStaff,
                      child: const Text('Ajouter'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Personnel affecté',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        const SizedBox(height: 8),
        if (event.staffIds.isEmpty)
          const EmptyView(message: 'Aucun contrôleur affecté à cet événement.')
        else
          ...event.staffIds.map(
            (id) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.qr_code_scanner,
                    color: AppColors.primaryPurple),
                title: Text('Contrôleur ($id)'),
                trailing: IconButton(
                  tooltip: 'Retirer',
                  icon: const Icon(Icons.remove_circle_outline,
                      color: AppColors.dangerRed),
                  onPressed: isSubmitting ? null : () => onRemoveStaff(id),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
