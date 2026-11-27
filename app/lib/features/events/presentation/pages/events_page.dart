import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/event_artwork.dart';
import '../../../../core/widgets/gradient_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../auth/domain/entities/user.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../clubs/domain/entities/club.dart';
import '../../../clubs/presentation/bloc/clubs_bloc.dart';
import '../../../tickets/presentation/bloc/tickets_bloc.dart';
import '../../domain/entities/event.dart';
import '../bloc/events_bloc.dart';
import '../widgets/event_card.dart';

class EventsPage extends StatelessWidget {
  const EventsPage({super.key, this.initialClubId});

  final String? initialClubId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) {
        final bloc = sl<EventsBloc>();
        if (initialClubId != null && initialClubId!.isNotEmpty) {
          bloc.add(EventsClubFilterChanged(initialClubId));
        } else {
          bloc.add(const EventsStarted());
        }
        return bloc;
      },
      child: const _EventsView(),
    );
  }
}

class _EventsView extends StatefulWidget {
  const _EventsView();

  @override
  State<_EventsView> createState() => _EventsViewState();
}

class _EventsViewState extends State<_EventsView> {
  final _scroll = ScrollController();
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200) {
      context.read<EventsBloc>().add(const EventsNextPageRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthBloc b) => b.state.user);
    final clubs = context.select((ClubsBloc b) => b.state.clubs);
    final clubNames = {for (final c in clubs) c.id: c.name};
    final upcomingCount =
        context.select((TicketsBloc b) => b.state.upcomingTickets.length);

    return Scaffold(
      body: BlocBuilder<EventsBloc, EventsState>(
        builder: (context, state) {
          final featured = state.events.isNotEmpty ? state.events.first : null;
          return RefreshIndicator(
            onRefresh: () async {
              context.read<EventsBloc>().add(const EventsStarted());
              context.read<ClubsBloc>().add(const ClubsStarted());
            },
            child: CustomScrollView(
              controller: _scroll,
              slivers: [
                SliverToBoxAdapter(
                  child: GradientHeader(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.confirmation_number_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'EventPass',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    'Vivez les meilleurs événements du campus !',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (user != null &&
                                (user.role == UserRole.organizer ||
                                    user.role == UserRole.admin))
                              IconButton(
                                tooltip: 'Espace Organisateur',
                                icon: const Icon(Icons.dashboard_outlined,
                                    color: Colors.white),
                                onPressed: () =>
                                    context.go('/organizer/dashboard'),
                              ),
                            Stack(
                              children: [
                                IconButton(
                                  tooltip: 'Alertes & Favoris',
                                  icon: const Icon(
                                      Icons.notifications_none_rounded,
                                      color: Colors.white),
                                  onPressed: () =>
                                      context.go('/notifications'),
                                ),
                                if (upcomingCount > 0)
                                  Positioned(
                                    right: 8,
                                    top: 8,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(
                                        color: AppColors.dangerRed,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Text(
                                        '$upcomingCount',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _searchCtrl,
                          decoration: InputDecoration(
                            hintText: 'Rechercher un événement...',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Effacer',
                                    icon: const Icon(Icons.close),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() {});
                                      context
                                          .read<EventsBloc>()
                                          .add(const EventsSearchChanged(''));
                                    },
                                  )
                                : null,
                          ),
                          onChanged: (value) {
                            setState(() {});
                            context
                                .read<EventsBloc>()
                                .add(EventsSearchChanged(value));
                          },
                        ),
                        if (featured != null &&
                            state.query.isEmpty &&
                            state.clubId == null) ...[
                          const SizedBox(height: 16),
                          _FeaturedBanner(
                            event: featured,
                            clubName: clubNames[featured.clubId],
                            onTap: () => context.push('/events/${featured.id}',
                                extra: featured),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (clubs.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _ClubsQuickRow(
                      clubs: clubs,
                      selectedClubId: state.clubId,
                      onSelect: (clubId) => context
                          .read<EventsBloc>()
                          .add(EventsClubFilterChanged(clubId)),
                      onSeeAll: () => context.go('/clubs'),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          state.clubId != null
                              ? 'Événements • ${clubNames[state.clubId] ?? 'Club'}'
                              : 'Événements à venir',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                            context
                                .read<EventsBloc>()
                                .add(const EventsClubFilterChanged(null));
                            context
                                .read<EventsBloc>()
                                .add(const EventsSearchChanged(''));
                          },
                          child: const Text('Voir tout >'),
                        ),
                      ],
                    ),
                  ),
                ),
                switch (state.status) {
                  EventsStatus.initial ||
                  EventsStatus.loading =>
                    const SliverFillRemaining(child: LoadingView()),
                  EventsStatus.error => SliverFillRemaining(
                      child: ErrorView(
                        message: state.failure?.message ??
                            'Une erreur est survenue.',
                        onRetry: () => context
                            .read<EventsBloc>()
                            .add(const EventsStarted()),
                      ),
                    ),
                  EventsStatus.success when state.events.isEmpty =>
                    const SliverFillRemaining(
                      child: EmptyView(
                        message:
                            'Aucun événement ne correspond à votre recherche.',
                      ),
                    ),
                  EventsStatus.success => SliverList.builder(
                      itemCount: state.events.length +
                          (state.isFetchingMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= state.events.length) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        final event = state.events[index];
                        return EventCard(
                          event: event,
                          clubName: clubNames[event.clubId],
                          onTap: () => context.push('/events/${event.id}',
                              extra: event),
                        );
                      },
                    ),
                },
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FeaturedBanner extends StatelessWidget {
  const _FeaturedBanner({
    required this.event,
    this.clubName,
    required this.onTap,
  });

  final Event event;
  final String? clubName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            Positioned.fill(
              child: EventCoverImage(
                title: event.title,
                clubName: clubName,
                darken: true,
              ),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (clubName != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        clubName!,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    event.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatEventDate(event.startsAt)} • ${event.location}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'S’inscrire maintenant →',
                      style: TextStyle(
                        color: AppColors.primaryPurple,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClubsQuickRow extends StatelessWidget {
  const _ClubsQuickRow({
    required this.clubs,
    required this.selectedClubId,
    required this.onSelect,
    required this.onSeeAll,
  });

  final List<Club> clubs;
  final String? selectedClubId;
  final ValueChanged<String?> onSelect;
  final VoidCallback onSeeAll;

  IconData _iconForClub(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('info') || lower.contains('tech')) {
      return Icons.computer_rounded;
    }
    if (lower.contains('art') || lower.contains('culture')) {
      return Icons.theater_comedy_rounded;
    }
    if (lower.contains('sport')) return Icons.emoji_events_rounded;
    if (lower.contains('entre')) return Icons.school_rounded;
    return Icons.groups_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        children: [
          _QuickIconItem(
            label: 'Tous',
            icon: Icons.apps_rounded,
            selected: selectedClubId == null,
            onTap: () => onSelect(null),
          ),
          ...clubs.take(4).map(
                (c) => _QuickIconItem(
                  label: c.name.replaceFirst('Club ', ''),
                  icon: _iconForClub(c.name),
                  selected: selectedClubId == c.id,
                  onTap: () =>
                      onSelect(selectedClubId == c.id ? null : c.id),
                ),
              ),
          _QuickIconItem(
            label: 'Autres',
            icon: Icons.more_horiz_rounded,
            selected: false,
            onTap: onSeeAll,
          ),
        ],
      ),
    );
  }
}

class _QuickIconItem extends StatelessWidget {
  const _QuickIconItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          width: 68,
          child: Column(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: selected
                    ? AppColors.primaryPurple
                    : AppColors.primaryPurple.withValues(alpha: 0.1),
                child: Icon(
                  icon,
                  color: selected ? Colors.white : AppColors.primaryPurple,
                  size: 22,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppColors.primaryPurple : AppColors.textDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
