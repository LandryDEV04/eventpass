import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/gradient_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../auth/domain/entities/user.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../bloc/scanner_bloc.dart';

class ScannerPage extends StatelessWidget {
  const ScannerPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthBloc b) => b.state.user);
    final preferredScope =
        (user?.role == UserRole.organizer || user?.role == UserRole.admin)
            ? 'managed'
            : 'assigned';
    return BlocProvider(
      create: (_) =>
          sl<ScannerBloc>()..add(ScannerStarted(preferredScope: preferredScope)),
      child: const _ScannerView(),
    );
  }
}

class _ScannerView extends StatefulWidget {
  const _ScannerView();

  @override
  State<_ScannerView> createState() => _ScannerViewState();
}

class _ScannerViewState extends State<_ScannerView> {
  int _tabIndex = 0;
  bool _useCamera = !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  final _manualCtrl = TextEditingController();
  MobileScannerController? _cameraController;
  String? _lastScannedPayload;

  @override
  void initState() {
    super.initState();
    if (_useCamera) {
      _cameraController = MobileScannerController();
    }
  }

  @override
  void dispose() {
    _manualCtrl.dispose();
    _cameraController?.dispose();
    super.dispose();
  }

  void _submitPayload(String payload) {
    final trimmed = payload.trim();
    if (trimmed.isEmpty) return;
    context.read<ScannerBloc>().add(ScannerPayloadSubmitted(trimmed));
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthBloc b) => b.state.user);
    final preferredScope =
        (user?.role == UserRole.organizer || user?.role == UserRole.admin)
            ? 'managed'
            : 'assigned';

    return BlocConsumer<ScannerBloc, ScannerState>(
      listener: (context, state) {
        if (state.syncMessage != null) {
          showAppSnackBar(context, state.syncMessage!);
        }
      },
      builder: (context, state) {
        return Scaffold(
          backgroundColor: const Color(0xFF0E0924),
          body: SafeArea(
            child: Column(
              children: [
                _Header(
                  state: state,
                  onRefresh: () => context
                      .read<ScannerBloc>()
                      .add(ScannerStarted(preferredScope: preferredScope)),
                ),
                Expanded(
                  child: switch (state.status) {
                    ScannerLoadStatus.initial ||
                    ScannerLoadStatus.loading =>
                      const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                    ScannerLoadStatus.error => Theme(
                        data: ThemeData.dark(),
                        child: ErrorView(
                          message:
                              state.failure?.message ?? 'Erreur de chargement',
                          onRetry: () => context.read<ScannerBloc>().add(
                              ScannerStarted(preferredScope: preferredScope)),
                        ),
                      ),
                    ScannerLoadStatus.ready => IndexedStack(
                        index: _tabIndex,
                        children: [
                          _buildScannerTab(context, state),
                          _buildHistoryTab(context, state),
                          _buildSettingsTab(context, state, user),
                        ],
                      ),
                  },
                ),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tabIndex,
            onDestinationSelected: (i) => setState(() => _tabIndex = i),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.qr_code_scanner),
                label: 'Scanner',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: state.pendingOutbox.isNotEmpty,
                  label: Text('${state.pendingOutbox.length}'),
                  child: const Icon(Icons.history),
                ),
                label: 'Historique',
              ),
              const NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                label: 'Paramètres',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildScannerTab(BuildContext context, ScannerState state) {
    if (state.events.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Aucun événement actif ne vous est affecté pour le contrôle d’entrée.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<String>(
          initialValue: state.selectedEventId,
          dropdownColor: const Color(0xFF1F1647),
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.08),
            labelText: 'Événement contrôlé',
            labelStyle: const TextStyle(color: Colors.white70),
          ),
          items: state.events
              .map((e) => DropdownMenuItem(
                    value: e.id,
                    child: Text(
                      e.title,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ))
              .toList(),
          onChanged: (id) {
            if (id != null) {
              context.read<ScannerBloc>().add(ScannerEventSelected(id));
            }
          },
        ),
        const SizedBox(height: 14),
        if (state.feedback != null)
          _FeedbackCard(
            feedback: state.feedback!,
            onNext: () {
              _lastScannedPayload = null;
              _manualCtrl.clear();
              context.read<ScannerBloc>().add(const ScannerFeedbackCleared());
            },
          )
        else ...[
          if (_useCamera && _cameraController != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 250,
                child: Stack(
                  children: [
                    MobileScanner(
                      controller: _cameraController!,
                      onDetect: (capture) {
                        if (state.isProcessing) return;
                        final code = capture.barcodes.firstOrNull?.rawValue;
                        if (code != null && code != _lastScannedPayload) {
                          _lastScannedPayload = code;
                          _submitPayload(code);
                        }
                      },
                    ),
                    Center(
                      child: Container(
                        width: 180,
                        height: 180,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AppColors.successGreen,
                            width: 2.5,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Container(
              height: 140,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.successGreen.withValues(alpha: 0.6),
                  width: 1.5,
                ),
              ),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.qr_code_2,
                        size: 48, color: AppColors.successGreen),
                    SizedBox(height: 8),
                    Text(
                      'Saisissez ou collez un code QR EP1.*',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _manualCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.08),
                    hintText: 'EP1.<event>.<ticket>.<nonce>.<sig>',
                    hintStyle: const TextStyle(color: Colors.white38),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.successGreen,
                ),
                onPressed: state.isProcessing
                    ? null
                    : () => _submitPayload(_manualCtrl.text),
                child: state.isProcessing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Valider'),
              ),
            ],
          ),
          if (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => setState(() => _useCamera = !_useCamera),
              icon: Icon(
                _useCamera ? Icons.keyboard : Icons.camera_alt_outlined,
                color: Colors.white70,
              ),
              label: Text(
                _useCamera
                    ? 'Basculer en saisie manuelle'
                    : 'Activer la caméra',
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildHistoryTab(BuildContext context, ScannerState state) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (state.pendingOutbox.isNotEmpty) ...[
          Card(
            color: const Color(0xFF281B4E),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.cloud_off, color: AppColors.warningAmber),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${state.pendingOutbox.length} scan(s) hors ligne en attente',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: AppColors.warningAmber),
                    onPressed: state.isProcessing
                        ? null
                        : () => context
                            .read<ScannerBloc>()
                            .add(const ScannerSyncRequested()),
                    icon: const Icon(Icons.sync),
                    label: const Text('Synchroniser maintenant'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        const Text(
          'Passages enregistrés',
          style: TextStyle(
              color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 8),
        if (state.checkIns.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Aucun passage validé pour cet événement.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white60),
            ),
          )
        else
          ...state.checkIns.map(
            (c) => Card(
              color: Colors.white.withValues(alpha: 0.08),
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.check_circle,
                    color: AppColors.successGreen),
                title: Text(
                  c.holderName ?? 'Billet ${c.ticketId}',
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${formatEventDate(c.scannedAt)} • mode ${c.mode}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSettingsTab(
      BuildContext context, ScannerState state, User? user) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: Colors.white.withValues(alpha: 0.08),
          child: SwitchListTile(
            title: const Text('Mode hors ligne',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
            subtitle: const Text(
              'Stocke les scans localement avant synchronisation',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            value: state.offlineMode,
            onChanged: (v) =>
                context.read<ScannerBloc>().add(ScannerOfflineToggled(v)),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: Colors.white.withValues(alpha: 0.08),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.explore_outlined, color: Colors.white),
                title: const Text('Accueil Événements',
                    style: TextStyle(color: Colors.white)),
                trailing: const Icon(Icons.chevron_right, color: Colors.white70),
                onTap: () => context.go('/events'),
              ),
              if (user?.role == UserRole.admin) ...[
                const Divider(height: 1, color: Colors.white12),
                ListTile(
                  leading: const Icon(Icons.dashboard_outlined,
                      color: Colors.white),
                  title: const Text('Tableau de bord Organisateur',
                      style: TextStyle(color: Colors.white)),
                  trailing:
                      const Icon(Icons.chevron_right, color: Colors.white70),
                  onTap: () => context.go('/organizer/dashboard'),
                ),
              ],
              const Divider(height: 1, color: Colors.white12),
              ListTile(
                leading: const Icon(Icons.logout, color: AppColors.dangerRed),
                title: const Text('Se déconnecter',
                    style: TextStyle(color: AppColors.dangerRed)),
                onTap: () =>
                    context.read<AuthBloc>().add(const AuthLogoutRequested()),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.state, required this.onRefresh});

  final ScannerState state;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.white12)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.successGreen.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.qr_code_scanner,
                color: AppColors.successGreen),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Contrôle d’Entrée',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  state.offlineMode ? 'Mode hors ligne actif' : 'Mode en ligne',
                  style: TextStyle(
                    color: state.offlineMode
                        ? AppColors.warningAmber
                        : AppColors.successGreen,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Actualiser',
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: onRefresh,
          ),
        ],
      ),
    );
  }
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({required this.feedback, required this.onNext});

  final ScanFeedback feedback;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (feedback.type) {
      ScanOutcomeType.valid => (AppColors.successGreen, Icons.check_circle),
      ScanOutcomeType.queuedOffline => (
          AppColors.warningAmber,
          Icons.cloud_off
        ),
      ScanOutcomeType.invalid => (AppColors.dangerRed, Icons.cancel),
    };

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 2),
      ),
      child: Column(
        children: [
          Icon(icon, size: 64, color: color),
          const SizedBox(height: 12),
          Text(
            feedback.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            feedback.subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: color),
              onPressed: onNext,
              child: const Text('Scanner un autre billet'),
            ),
          ),
        ],
      ),
    );
  }
}
