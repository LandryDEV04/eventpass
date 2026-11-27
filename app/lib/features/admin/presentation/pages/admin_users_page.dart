import 'package:flutter/material.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/result/result.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/gradient_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../auth/domain/entities/user.dart';
import '../../data/repositories/admin_users_repository_impl.dart';

class AdminUsersPage extends StatefulWidget {
  const AdminUsersPage({super.key});

  @override
  State<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends State<AdminUsersPage> {
  List<User> _users = [];
  UserRole? _roleFilter;
  bool _pendingOnly = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await sl<AdminUsersRepository>().getUsers(
      role: _roleFilter,
      pendingOnly: _pendingOnly,
    );
    if (!mounted) return;
    switch (res) {
      case Success(:final value):
        setState(() {
          _users = value.items;
          _loading = false;
        });
      case Err(:final failure):
        setState(() {
          _error = failure.message;
          _loading = false;
        });
    }
  }

  Future<void> _updateUser(
    User user, {
    UserRole? role,
    bool clearRequestedRole = false,
    bool? isActive,
  }) async {
    final res = await sl<AdminUsersRepository>().updateUser(
      user.id,
      role: role,
      clearRequestedRole: clearRequestedRole,
      isActive: isActive,
    );
    if (!mounted) return;
    switch (res) {
      case Success(:final value):
        setState(() {
          _users = _users
              .map((u) => u.id == value.id ? value : u)
              .where((u) => !_pendingOnly || u.requestedRole != null)
              .toList();
        });
        showAppSnackBar(context, 'Compte de ${value.name} mis à jour.');
      case Err(:final failure):
        showAppSnackBar(context, failure.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Utilisateurs (Admin)',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Tous'),
                  selected: _roleFilter == null && !_pendingOnly,
                  onSelected: (_) {
                    _roleFilter = null;
                    _pendingOnly = false;
                    _load();
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Demandes en attente'),
                  selected: _pendingOnly,
                  onSelected: (_) {
                    _roleFilter = null;
                    _pendingOnly = true;
                    _load();
                  },
                ),
                const SizedBox(width: 8),
                for (final r in UserRole.values) ...[
                  ChoiceChip(
                    label: Text(r.name),
                    selected: !_pendingOnly && _roleFilter == r,
                    onSelected: (_) {
                      _roleFilter = r;
                      _pendingOnly = false;
                      _load();
                    },
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const LoadingView()
                : _error != null
                    ? ErrorView(message: _error!, onRetry: _load)
                    : _users.isEmpty
                        ? EmptyView(
                            message: _pendingOnly
                                ? 'Aucune demande de rôle en attente.'
                                : 'Aucun utilisateur trouvé.',
                          )
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _users.length,
                              itemBuilder: (context, index) {
                                final u = _users[index];
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 6),
                                    child: Column(
                                      children: [
                                        ListTile(
                                          leading: CircleAvatar(
                                            backgroundColor: u.isActive
                                                ? AppColors.primaryPurple
                                                    .withValues(alpha: 0.14)
                                                : AppColors.dangerRed
                                                    .withValues(alpha: 0.14),
                                            child: Icon(
                                              Icons.person,
                                              color: u.isActive
                                                  ? AppColors.primaryPurple
                                                  : AppColors.dangerRed,
                                            ),
                                          ),
                                          title: Text(u.name,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w700)),
                                          subtitle: Text(
                                              '${u.email} • ${u.role.name}'),
                                          trailing: PopupMenuButton<String>(
                                            onSelected: (action) {
                                              if (action == 'toggle_active') {
                                                _updateUser(u,
                                                    isActive: !u.isActive);
                                              } else {
                                                _updateUser(u,
                                                    role: UserRole.values
                                                        .byName(action),
                                                    clearRequestedRole: true);
                                              }
                                            },
                                            itemBuilder: (_) => [
                                              for (final role in UserRole.values)
                                                PopupMenuItem(
                                                  value: role.name,
                                                  child: Text(
                                                      'Rôle : ${role.name}'),
                                                ),
                                              const PopupMenuDivider(),
                                              PopupMenuItem(
                                                value: 'toggle_active',
                                                child: Text(
                                                  u.isActive
                                                      ? 'Désactiver le compte'
                                                      : 'Réactiver le compte',
                                                  style: TextStyle(
                                                    color: u.isActive
                                                        ? AppColors.dangerRed
                                                        : AppColors.successGreen,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (u.requestedRole != null)
                                          Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                                16, 0, 16, 10),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    'Demande : ${u.requestedRole!.name}',
                                                    style: const TextStyle(
                                                      color: AppColors
                                                          .warningAmber,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                ),
                                                OutlinedButton(
                                                  onPressed: () => _updateUser(
                                                    u,
                                                    clearRequestedRole: true,
                                                  ),
                                                  child: const Text('Refuser'),
                                                ),
                                                const SizedBox(width: 8),
                                                FilledButton(
                                                  style: FilledButton.styleFrom(
                                                    backgroundColor:
                                                        AppColors.successGreen,
                                                  ),
                                                  onPressed: () => _updateUser(
                                                    u,
                                                    role: u.requestedRole,
                                                    clearRequestedRole: true,
                                                  ),
                                                  child:
                                                      const Text('Approuver'),
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}
