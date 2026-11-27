import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/event_artwork.dart';
import '../../../../core/widgets/gradient_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../auth/domain/entities/user.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/entities/club.dart';
import '../bloc/clubs_bloc.dart';

class ClubsPage extends StatefulWidget {
  const ClubsPage({super.key});

  @override
  State<ClubsPage> createState() => _ClubsPageState();
}

class _ClubsPageState extends State<ClubsPage> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showCreateClubDialog() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouveau club'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Nom du club *'),
                validator: (v) => (v == null || v.trim().length < 2)
                    ? '2 caractères minimum'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.of(ctx).pop(true);
            },
            child: const Text('Créer'),
          ),
        ],
      ),
    );

    if (created == true && mounted) {
      context.read<ClubsBloc>().add(ClubCreateRequested(
            name: nameCtrl.text.trim(),
            description: descCtrl.text.trim(),
          ));
    }
    nameCtrl.dispose();
    descCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthBloc b) => b.state.user);
    final canCreate =
        user?.role == UserRole.organizer || user?.role == UserRole.admin;

    return BlocListener<ClubsBloc, ClubsState>(
      listener: (context, state) {
        if (state.actionMessage != null) {
          showAppSnackBar(context, state.actionMessage!);
        } else if (state.failure != null &&
            state.status == ClubsStatus.success) {
          showAppSnackBar(context, state.failure!.message, isError: true);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Clubs & Catégories',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [
            if (canCreate)
              IconButton(
                tooltip: 'Créer un club',
                icon: const Icon(Icons.add_circle_outline),
                onPressed: _showCreateClubDialog,
              ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Rechercher un club...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          tooltip: 'Effacer',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                            context
                                .read<ClubsBloc>()
                                .add(const ClubsSearchChanged(''));
                          },
                        )
                      : null,
                ),
                onChanged: (v) {
                  setState(() {});
                  context.read<ClubsBloc>().add(ClubsSearchChanged(v));
                },
              ),
            ),
            Expanded(
              child: BlocBuilder<ClubsBloc, ClubsState>(
                builder: (context, state) {
                  switch (state.status) {
                    case ClubsStatus.initial:
                    case ClubsStatus.loading:
                      return const LoadingView();
                    case ClubsStatus.error:
                      return ErrorView(
                        message: state.failure?.message ?? 'Erreur de chargement',
                        onRetry: () =>
                            context.read<ClubsBloc>().add(const ClubsStarted()),
                      );
                    case ClubsStatus.success:
                      if (state.clubs.isEmpty) {
                        return const EmptyView(
                          message: 'Aucun club trouvé.',
                        );
                      }
                      return RefreshIndicator(
                        onRefresh: () async => context
                            .read<ClubsBloc>()
                            .add(const ClubsStarted()),
                        child: GridView.builder(
                          padding: const EdgeInsets.all(16),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 0.96,
                          ),
                          itemCount: state.clubs.length,
                          itemBuilder: (context, index) =>
                              _ClubTile(club: state.clubs[index], index: index),
                        ),
                      );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClubTile extends StatelessWidget {
  const _ClubTile({required this.club, required this.index});

  final Club club;
  final int index;

  IconData _icon() {
    final lower = club.name.toLowerCase();
    if (lower.contains('info') || lower.contains('tech')) {
      return Icons.computer_rounded;
    }
    if (lower.contains('art') || lower.contains('culture')) {
      return Icons.theater_comedy_rounded;
    }
    if (lower.contains('sport')) return Icons.sports_soccer_rounded;
    if (lower.contains('entre')) return Icons.lightbulb_outline_rounded;
    return Icons.groups_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => context.go('/events?clubId=${club.id}'),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            EventCoverImage(title: club.name, darken: true),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: Colors.white.withValues(alpha: 0.24),
                    child: Icon(_icon(), color: Colors.white, size: 22),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        club.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      if (club.description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          club.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 11),
                        ),
                      ],
                    ],
                  ),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'Voir événements →',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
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
