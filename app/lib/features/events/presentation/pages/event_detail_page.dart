import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/result/result.dart';
import '../../../../core/storage/local_prefs.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/event_artwork.dart';
import '../../../../core/widgets/gradient_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../clubs/presentation/bloc/clubs_bloc.dart';
import '../../../tickets/domain/entities/ticket.dart';
import '../../../tickets/presentation/bloc/tickets_bloc.dart';
import '../../domain/entities/event.dart';
import '../../domain/repositories/events_repository.dart';

class EventDetailPage extends StatefulWidget {
  const EventDetailPage({
    super.key,
    required this.eventId,
    this.initialEvent,
  });

  final String eventId;
  final Event? initialEvent;

  @override
  State<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends State<EventDetailPage> {
  Event? _event;
  bool _loading = true;
  String? _error;
  bool _isFavorite = false;

  @override
  void initState() {
    super.initState();
    _event = widget.initialEvent;
    _load();
  }

  Future<void> _load() async {
    final favs = await sl<LocalPrefs>().getFavoriteEventIds();
    if (mounted) {
      setState(() => _isFavorite = favs.contains(widget.eventId));
    }
    final res = await sl<EventsRepository>().getEvent(widget.eventId);
    if (!mounted) return;
    switch (res) {
      case Success(:final value):
        setState(() {
          _event = value;
          _loading = false;
          _error = null;
        });
      case Err(:final failure):
        setState(() {
          _loading = false;
          if (_event == null) _error = failure.message;
        });
    }
  }

  Future<void> _toggleFavorite() async {
    final updated = await sl<LocalPrefs>().toggleFavoriteEvent(widget.eventId);
    if (!mounted) return;
    final fav = updated.contains(widget.eventId);
    setState(() => _isFavorite = fav);
    showAppSnackBar(
      context,
      fav ? 'Ajouté aux favoris' : 'Retiré des favoris',
    );
  }

  Future<void> _shareEvent(Event event) async {
    final summary =
        '${event.title}\n📅 ${formatEventDate(event.startsAt)}\n📍 ${event.location}';
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) return;
    showAppSnackBar(context, 'Infos de l’événement copiées pour partage.');
  }

  Future<void> _confirmCancelTicket(Ticket ticket) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Annuler votre billet ?'),
        content: const Text(
          'Votre place sera libérée et attribuée au prochain participant en liste d’attente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Garder mon billet'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Annuler le billet'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      context.read<TicketsBloc>().add(TicketCancelRequested(ticket.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final clubs = context.select((ClubsBloc b) => b.state.clubs);
    final clubName = clubs
        .where((c) => c.id == _event?.clubId)
        .map((c) => c.name)
        .firstOrNull;

    return BlocListener<TicketsBloc, TicketsState>(
      listener: (context, state) {
        if (state.actionMessage != null) {
          showAppSnackBar(context, state.actionMessage!);
          _load();
          context.read<TicketsBloc>().add(const TicketsMessageCleared());
        } else if (state.failure != null) {
          showAppSnackBar(context, state.failure!.message, isError: true);
          context.read<TicketsBloc>().add(const TicketsMessageCleared());
        }
      },
      child: Scaffold(
        body: _loading && _event == null
            ? const LoadingView()
            : _error != null && _event == null
                ? ErrorView(message: _error!, onRetry: _load)
                : _buildContent(context, _event!, clubName),
      ),
    );
  }

  Widget _buildContent(
      BuildContext context, Event event, String? clubName) {
    final ticketState = context.watch<TicketsBloc>().state;
    final myTicket = ticketState.activeTicketForEvent(event.id);

    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 230,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      EventCoverImage(
                        title: event.title,
                        clubName: clubName,
                        borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(28)),
                        darken: true,
                      ),
                      SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                CircleAvatar(
                                  backgroundColor:
                                      Colors.black.withValues(alpha: 0.45),
                                  child: IconButton(
                                    tooltip: 'Retour',
                                    icon: const Icon(Icons.arrow_back,
                                        color: Colors.white),
                                    onPressed: () => context.pop(),
                                  ),
                                ),
                                Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor:
                                          Colors.black.withValues(alpha: 0.45),
                                      child: IconButton(
                                        tooltip: 'Partager',
                                        icon: const Icon(Icons.share_outlined,
                                            color: Colors.white),
                                        onPressed: () => _shareEvent(event),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    CircleAvatar(
                                      backgroundColor:
                                          Colors.black.withValues(alpha: 0.45),
                                      child: IconButton(
                                        tooltip: 'Favori',
                                        icon: Icon(
                                          _isFavorite
                                              ? Icons.favorite
                                              : Icons.favorite_border,
                                          color: _isFavorite
                                              ? const Color(0xFFFF6B81)
                                              : Colors.white,
                                        ),
                                        onPressed: _toggleFavorite,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.all(20),
                sliver: SliverList.list(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            event.title,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textDark,
                            ),
                          ),
                        ),
                        if (clubName != null) ...[
                          const SizedBox(width: 8),
                          Chip(
                            backgroundColor:
                                AppColors.primaryPurple.withValues(alpha: 0.12),
                            label: Text(
                              clubName,
                              style: const TextStyle(
                                color: AppColors.primaryPurple,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    _InfoRow(
                      icon: Icons.calendar_today_outlined,
                      text:
                          '${formatEventDate(event.startsAt)} → ${formatShortTime(event.endsAt)}',
                    ),
                    const SizedBox(height: 8),
                    _InfoRow(
                      icon: Icons.location_on_outlined,
                      text: event.location,
                    ),
                    const SizedBox(height: 8),
                    _InfoRow(
                      icon: Icons.people_outline,
                      text: event.isUnlimited
                          ? 'Entrée libre • Places illimitées'
                          : event.isFull
                              ? 'Complet (${event.capacity} places) — liste d’attente ouverte'
                              : '${event.seatsLeft} place(s) disponible(s) sur ${event.capacity}',
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'À propos de l’événement',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      event.description.isEmpty
                          ? 'Aucune description complémentaire fournie par l’organisateur.'
                          : event.description,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (myTicket != null)
                      _MyTicketSummaryCard(
                        ticket: myTicket,
                        onOpenTickets: () => context.go('/tickets'),
                        onCancel: myTicket.isCancellable
                            ? () => _confirmCancelTicket(myTicket)
                            : null,
                      )
                    else
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              const Icon(Icons.qr_code_2_rounded,
                                  size: 32, color: AppColors.primaryPurple),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Billet numérique gratuit',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700),
                                    ),
                                    Text(
                                      event.isFull
                                          ? 'Vous serez placé en liste d’attente et promu automatiquement si une place se libère.'
                                          : 'Recevez instantanément votre code QR signé pour l’entrée.',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.cardBorder)),
          ),
          child: SafeArea(
            top: false,
            child: _buildBottomAction(context, event, myTicket, ticketState.isSubmitting),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomAction(
    BuildContext context,
    Event event,
    Ticket? myTicket,
    bool isSubmitting,
  ) {
    if (event.isCancelled) {
      return const SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: null,
          child: Text('Événement annulé'),
        ),
      );
    }
    if (event.hasEnded) {
      return const SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: null,
          child: Text('Événement terminé'),
        ),
      );
    }
    if (myTicket != null) {
      return Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: () => context.go('/tickets'),
              icon: const Icon(Icons.qr_code_2),
              label: const Text('Voir mon billet'),
            ),
          ),
          if (myTicket.isCancellable) ...[
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed:
                  isSubmitting ? null : () => _confirmCancelTicket(myTicket),
              child: const Text('Annuler'),
            ),
          ],
        ],
      );
    }

    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: isSubmitting
            ? null
            : () => context
                .read<TicketsBloc>()
                .add(TicketRegisterRequested(event.id)),
        child: isSubmitting
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              )
            : Text(
                event.isFull
                    ? 'Rejoindre la liste d’attente →'
                    : 'S’inscrire maintenant →',
              ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primaryPurple),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 14, color: AppColors.textDark),
          ),
        ),
      ],
    );
  }
}

class _MyTicketSummaryCard extends StatelessWidget {
  const _MyTicketSummaryCard({
    required this.ticket,
    required this.onOpenTickets,
    this.onCancel,
  });

  final Ticket ticket;
  final VoidCallback onOpenTickets;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final isConfirmed = ticket.status == TicketStatus.confirmed;
    final isUsed = ticket.status == TicketStatus.used;
    final color = isConfirmed
        ? AppColors.successGreen
        : isUsed
            ? AppColors.textMuted
            : AppColors.warningAmber;
    final title = isConfirmed
        ? 'Place confirmée'
        : isUsed
            ? 'Billet déjà validé à l’entrée'
            : 'Liste d’attente • Rang #${ticket.waitlistSeq ?? '?'}';

    return Card(
      color: color.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isConfirmed
                      ? Icons.check_circle
                      : Icons.hourglass_top_rounded,
                  color: color,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: color, fontSize: 15),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton(
                  onPressed: onOpenTickets,
                  child: const Text('Ouvrir dans Mes billets'),
                ),
                if (onCancel != null)
                  TextButton(
                    onPressed: onCancel,
                    child: const Text(
                      'Annuler l’inscription',
                      style: TextStyle(color: AppColors.dangerRed),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
