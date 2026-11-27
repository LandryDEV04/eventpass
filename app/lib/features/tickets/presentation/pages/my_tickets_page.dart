import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/event_artwork.dart';
import '../../../../core/widgets/gradient_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domain/entities/ticket.dart';
import '../bloc/tickets_bloc.dart';

class MyTicketsPage extends StatefulWidget {
  const MyTicketsPage({super.key});

  @override
  State<MyTicketsPage> createState() => _MyTicketsPageState();
}

class _MyTicketsPageState extends State<MyTicketsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    context.read<TicketsBloc>().add(const TicketsStarted());
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _showFilterSheet(TicketStatus? current) async {
    final picked = await showModalBottomSheet<TicketStatus?>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('Filtrer par statut',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            ListTile(
              title: const Text('Tous les billets'),
              trailing: current == null ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(ctx).pop(null),
            ),
            for (final s in TicketStatus.values)
              ListTile(
                title: Text(_statusLabel(s)),
                trailing: current == s ? const Icon(Icons.check) : null,
                onTap: () => Navigator.of(ctx).pop(s),
              ),
          ],
        ),
      ),
    );
    if (mounted) {
      context.read<TicketsBloc>().add(TicketsStarted(statusFilter: picked));
    }
  }

  String _statusLabel(TicketStatus s) => switch (s) {
        TicketStatus.confirmed => 'Confirmés (QR actif)',
        TicketStatus.waitlisted => 'Liste d’attente',
        TicketStatus.used => 'Utilisés',
        TicketStatus.cancelled => 'Annulés',
      };

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TicketsBloc, TicketsState>(
      listener: (context, state) {
        if (state.actionMessage != null) {
          showAppSnackBar(context, state.actionMessage!);
          context.read<TicketsBloc>().add(const TicketsMessageCleared());
        } else if (state.failure != null) {
          showAppSnackBar(context, state.failure!.message, isError: true);
          context.read<TicketsBloc>().add(const TicketsMessageCleared());
        }
      },
      builder: (context, state) {
        final upcoming = state.upcomingTickets;
        final past = state.pastTickets;

        return Scaffold(
          body: Column(
            children: [
              GradientHeader(
                borderRadius: BorderRadius.zero,
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Mes billets',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Filtrer',
                          icon: Icon(
                            state.statusFilter != null
                                ? Icons.filter_alt
                                : Icons.filter_list,
                            color: Colors.white,
                          ),
                          onPressed: () => _showFilterSheet(state.statusFilter),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TabBar(
                      controller: _tabs,
                      labelColor: Colors.white,
                      unselectedLabelColor: Colors.white60,
                      indicatorColor: Colors.white,
                      indicatorWeight: 3,
                      tabs: [
                        Tab(text: 'À venir (${upcoming.length})'),
                        Tab(text: 'Passés (${past.length})'),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: switch (state.status) {
                  TicketsLoadStatus.initial ||
                  TicketsLoadStatus.loading =>
                    const LoadingView(),
                  TicketsLoadStatus.error => ErrorView(
                      message: state.failure?.message ??
                          'Impossible de charger vos billets.',
                      onRetry: () => context
                          .read<TicketsBloc>()
                          .add(TicketsStarted(statusFilter: state.statusFilter)),
                    ),
                  TicketsLoadStatus.success => TabBarView(
                      controller: _tabs,
                      children: [
                        _TicketsList(
                          tickets: upcoming,
                          emptyMessage: 'Aucun billet à venir.',
                          isSubmitting: state.isSubmitting,
                        ),
                        _TicketsList(
                          tickets: past,
                          emptyMessage: 'Aucun billet passé ou annulé.',
                          isSubmitting: state.isSubmitting,
                        ),
                      ],
                    ),
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TicketsList extends StatelessWidget {
  const _TicketsList({
    required this.tickets,
    required this.emptyMessage,
    required this.isSubmitting,
  });

  final List<Ticket> tickets;
  final String emptyMessage;
  final bool isSubmitting;

  @override
  Widget build(BuildContext context) {
    if (tickets.isEmpty) {
      return EmptyView(message: emptyMessage);
    }
    return RefreshIndicator(
      onRefresh: () async =>
          context.read<TicketsBloc>().add(const TicketsStarted()),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: tickets.length,
        itemBuilder: (context, index) => _TicketCard(
          ticket: tickets[index],
          isSubmitting: isSubmitting,
        ),
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket, required this.isSubmitting});

  final Ticket ticket;
  final bool isSubmitting;

  Future<void> _showQrZoom(BuildContext context) async {
    if (ticket.qr == null) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                ticket.eventTitle,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              ),
              const SizedBox(height: 16),
              QrImageView(
                data: ticket.qr!,
                size: 240,
                backgroundColor: Colors.white,
              ),
              const SizedBox(height: 12),
              const Text(
                'Présentez ce QR à l’entrée',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.copy, size: 16),
                    label: const Text('Copier'),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: ticket.qr!));
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                        showAppSnackBar(context, 'Code QR copié dans le presse-papiers.');
                      }
                    },
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Fermer'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _shareTicket(BuildContext context) async {
    final date = ticket.eventStartsAt != null
        ? formatEventDate(ticket.eventStartsAt!)
        : '';
    final text =
        'Billet EventPass • ${ticket.eventTitle}\n$date\nLieu : ${ticket.eventLocation}\nStatut : ${ticket.status.name}';
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      showAppSnackBar(context, 'Détails du billet copiés pour partage.');
    }
  }

  Future<void> _confirmCancel(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Annuler ce billet ?'),
        content: Text(
          'Voulez-vous annuler votre inscription à « ${ticket.eventTitle} » ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Non'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Oui, annuler'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      context.read<TicketsBloc>().add(TicketCancelRequested(ticket.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final (statusText, statusColor, statusIcon) = switch (ticket.status) {
      TicketStatus.confirmed => (
          'Billet valide',
          AppColors.successGreen,
          Icons.check_circle,
        ),
      TicketStatus.waitlisted => (
          'Liste d’attente • Rang #${ticket.waitlistSeq ?? '?'}',
          AppColors.warningAmber,
          Icons.hourglass_top_rounded,
        ),
      TicketStatus.used => (
          'Billet utilisé',
          AppColors.textMuted,
          Icons.verified_outlined,
        ),
      TicketStatus.cancelled => (
          'Billet annulé',
          AppColors.dangerRed,
          Icons.cancel_outlined,
        ),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            InkWell(
              onTap: ticket.eventId.isNotEmpty
                  ? () => context.push('/events/${ticket.eventId}')
                  : null,
              child: Row(
                children: [
                  EventCoverImage(
                    title: ticket.eventTitle,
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
                          ticket.eventTitle,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        if (ticket.eventStartsAt != null)
                          Text(
                            formatEventDate(ticket.eventStartsAt!),
                            style: const TextStyle(
                                color: AppColors.textMuted, fontSize: 12),
                          ),
                        if (ticket.eventLocation.isNotEmpty)
                          Text(
                            ticket.eventLocation,
                            style: const TextStyle(
                                color: AppColors.textMuted, fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.textMuted),
                ],
              ),
            ),
            const Divider(height: 24),
            if (ticket.qr != null) ...[
              GestureDetector(
                onTap: () => _showQrZoom(context),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: QrImageView(
                    data: ticket.qr!,
                    size: 168,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(statusIcon, size: 18, color: statusColor),
                const SizedBox(width: 6),
                Text(
                  statusText,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (ticket.qr != null) ...[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _showQrZoom(context),
                      icon: const Icon(Icons.zoom_out_map, size: 18),
                      label: const Text('Agrandir QR'),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _shareTicket(context),
                    icon: const Icon(Icons.share_outlined, size: 18),
                    label: const Text('Partager'),
                  ),
                ),
                if (ticket.isCancellable) ...[
                  const SizedBox(width: 10),
                  IconButton(
                    tooltip: 'Annuler le billet',
                    icon: const Icon(Icons.delete_outline,
                        color: AppColors.dangerRed),
                    onPressed:
                        isSubmitting ? null : () => _confirmCancel(context),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
