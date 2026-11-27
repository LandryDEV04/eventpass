import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/result/result.dart';
import '../../../../core/storage/local_prefs.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/gradient_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../events/domain/entities/event.dart';
import '../../../events/domain/repositories/events_repository.dart';
import '../../domain/entities/ticket.dart';
import '../bloc/tickets_bloc.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<Event> _favorites = [];
  bool _loadingFavs = true;

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    final ids = await sl<LocalPrefs>().getFavoriteEventIds();
    if (ids.isEmpty) {
      if (mounted) setState(() => _loadingFavs = false);
      return;
    }
    final res = await sl<EventsRepository>().getEvents(limit: 50);
    if (!mounted) return;
    setState(() {
      _favorites = switch (res) {
        Success(:final value) =>
          value.items.where((e) => ids.contains(e.id)).toList(),
        Err() => const [],
      };
      _loadingFavs = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tickets = context.select((TicketsBloc b) => b.state.tickets);
    final upcoming = tickets.where((t) => t.isUpcoming).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Alertes & Favoris',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          context.read<TicketsBloc>().add(const TicketsStarted());
          await _loadFavorites();
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Rappels de billets',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 8),
            if (upcoming.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Aucune alerte active. Inscrivez-vous à un événement pour suivre vos billets et votre rang en liste d’attente.',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
              )
            else
              ...upcoming.map((t) {
                final isWait = t.status == TicketStatus.waitlisted;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: (isWait
                              ? AppColors.warningAmber
                              : AppColors.successGreen)
                          .withValues(alpha: 0.14),
                      child: Icon(
                        isWait ? Icons.hourglass_top : Icons.qr_code_2,
                        color: isWait
                            ? AppColors.warningAmber
                            : AppColors.successGreen,
                      ),
                    ),
                    title: Text(t.eventTitle,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      isWait
                          ? 'En liste d’attente (rang #${t.waitlistSeq ?? '?'})'
                          : 'Billet confirmé • ${t.eventStartsAt != null ? formatEventDate(t.eventStartsAt!) : ''}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/tickets'),
                  ),
                );
              }),
            const SizedBox(height: 20),
            const Text(
              'Événements favoris',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 8),
            if (_loadingFavs)
              const Padding(
                padding: EdgeInsets.all(24),
                child: LoadingView(),
              )
            else if (_favorites.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Aucun favori enregistré. Appuyez sur le cœur sur un événement pour le retrouver ici.',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
              )
            else
              ..._favorites.map(
                (e) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0x1AE91E63),
                      child: Icon(Icons.favorite, color: Color(0xFFE91E63)),
                    ),
                    title: Text(e.title,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                        '${formatEventDate(e.startsAt)} • ${e.location}'),
                    trailing: IconButton(
                      tooltip: 'Retirer des favoris',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        await sl<LocalPrefs>().toggleFavoriteEvent(e.id);
                        await _loadFavorites();
                      },
                    ),
                    onTap: () => context.push('/events/${e.id}', extra: e),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
