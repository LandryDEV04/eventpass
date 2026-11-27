import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_mode.dart';
import '../../../../core/config/env.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/theme/app_theme.dart';
import '../bloc/auth_bloc.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscurePassword = true;
  String? _selectedDemoEmail;

  @override
  void initState() {
    super.initState();
    context.read<AuthBloc>().add(const AuthErrorDismissed());
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(
          AuthLoginRequested(email: _email.text.trim(), password: _password.text),
        );
  }

  void _fillDemo(String email) {
    setState(() {
      _selectedDemoEmail = email;
      _email.text = email;
      _password.text = 'EventPass#2026';
    });
  }

  void _enableDemoAndRetry() {
    sl<AppModeController>().setUseFake(true);
    context.read<AuthBloc>().add(const AuthErrorDismissed());
    setState(() {});
    if (_email.text.trim().contains('@') && _password.text.isNotEmpty) {
      _submit();
    }
  }

  void _showHelpDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aide à la connexion'),
        content: const Text(
          'Serveur API configuré : ${Env.apiBaseUrl}\n\n'
          '• Si vous lancez le backend localement (npm run dev), vérifiez que MongoDB et l’API tournent sur le port 3000.\n'
          '• Sans serveur local, activez le « Mode démo » ci-dessous et choisissez un rôle (mot de passe : EventPass#2026).',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Compris'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mode = sl<AppModeController>();

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.authGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: BlocBuilder<AuthBloc, AuthState>(
                  builder: (context, state) {
                    final fieldErrors = state.fieldErrors;
                    final isNetworkError = state.failure is NetworkFailure;

                    return Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Center(
                            child: CircleAvatar(
                              radius: 34,
                              backgroundColor: Color(0x26FFFFFF),
                              child: Icon(
                                Icons.workspace_premium_rounded,
                                size: 36,
                                color: Color(0xFFFFC107),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'EventPass',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Gestion des événements & billetterie',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white70, fontSize: 14),
                          ),
                          const SizedBox(height: 24),
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1F1347),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.16),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextFormField(
                                  controller: _email,
                                  keyboardType: TextInputType.emailAddress,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor: const Color(0xFF2B1C5E),
                                    prefixIcon: const Icon(Icons.person_outline,
                                        color: Colors.white70),
                                    labelText: 'Email ou identifiant',
                                    labelStyle:
                                        const TextStyle(color: Colors.white70),
                                    errorText: fieldErrors['email'],
                                  ),
                                  validator: (v) =>
                                      (v == null || !v.contains('@'))
                                          ? 'Saisissez une adresse e-mail valide'
                                          : null,
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _password,
                                  obscureText: _obscurePassword,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor: const Color(0xFF2B1C5E),
                                    prefixIcon: const Icon(Icons.lock_outline,
                                        color: Colors.white70),
                                    suffixIcon: IconButton(
                                      tooltip: _obscurePassword
                                          ? 'Afficher'
                                          : 'Masquer',
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: Colors.white70,
                                      ),
                                      onPressed: () => setState(() =>
                                          _obscurePassword = !_obscurePassword),
                                    ),
                                    labelText: 'Mot de passe',
                                    labelStyle:
                                        const TextStyle(color: Colors.white70),
                                    errorText: fieldErrors['password'],
                                  ),
                                  validator: (v) => (v == null || v.isEmpty)
                                      ? 'Saisissez votre mot de passe'
                                      : null,
                                ),
                                if (state.failure != null &&
                                    fieldErrors.isEmpty) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.dangerRed
                                          .withValues(alpha: 0.22),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: AppColors.dangerRed
                                            .withValues(alpha: 0.6),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text(
                                          isNetworkError
                                              ? 'Serveur API inaccessible (${Env.apiBaseUrl}). Démarrez l’API ou passez en mode démo.'
                                              : state.failure!.message,
                                          style: const TextStyle(
                                              color: Colors.white, fontSize: 13),
                                        ),
                                        if (isNetworkError && !mode.useFake) ...[
                                          const SizedBox(height: 8),
                                          FilledButton.tonalIcon(
                                            onPressed: _enableDemoAndRetry,
                                            icon: const Icon(
                                                Icons.offline_bolt_outlined,
                                                size: 18),
                                            label: const Text(
                                                'Passer en mode démo (sans API)'),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 18),
                                FilledButton(
                                  onPressed:
                                      state.isSubmitting ? null : _submit,
                                  child: state.isSubmitting
                                      ? const SizedBox(
                                          height: 20,
                                          width: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Text('Se connecter'),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    TextButton(
                                      onPressed: _showHelpDialog,
                                      child: const Text(
                                        'Besoin d’aide ?',
                                        style: TextStyle(color: Colors.white70),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () => context.go('/register'),
                                      child: const Text(
                                        'Créer un compte',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Accès rapide par rôle (comptes de démonstration) :',
                            textAlign: TextAlign.center,
                            style:
                                TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _DemoRolePill(
                                label: 'Participant',
                                icon: Icons.person_outline,
                                selected:
                                    _selectedDemoEmail == 'alice@eventpass.test',
                                onTap: () => _fillDemo('alice@eventpass.test'),
                              ),
                              _DemoRolePill(
                                label: 'Organisateur',
                                icon: Icons.event_available_outlined,
                                selected: _selectedDemoEmail ==
                                    'organisateur1@eventpass.test',
                                onTap: () =>
                                    _fillDemo('organisateur1@eventpass.test'),
                              ),
                              _DemoRolePill(
                                label: 'Staff entrée',
                                icon: Icons.qr_code_scanner,
                                selected: _selectedDemoEmail ==
                                    'staff1@eventpass.test',
                                onTap: () => _fillDemo('staff1@eventpass.test'),
                              ),
                              _DemoRolePill(
                                label: 'Admin',
                                icon: Icons.admin_panel_settings_outlined,
                                selected:
                                    _selectedDemoEmail == 'admin@eventpass.test',
                                onTap: () => _fillDemo('admin@eventpass.test'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Center(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () {
                                mode.setUseFake(!mode.useFake);
                                context
                                    .read<AuthBloc>()
                                    .add(const AuthErrorDismissed());
                                setState(() {});
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: mode.useFake
                                      ? AppColors.successGreen
                                          .withValues(alpha: 0.22)
                                      : Colors.white.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: mode.useFake
                                        ? AppColors.successGreen
                                        : Colors.white24,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      mode.useFake
                                          ? Icons.check_circle_outline
                                          : Icons.cloud_outlined,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      mode.useFake
                                          ? 'Mode démo actif (sans serveur) • Toucher pour API'
                                          : 'Mode API (${Env.apiBaseUrl}) • Toucher pour Démo',
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DemoRolePill extends StatelessWidget {
  const _DemoRolePill({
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
    return Material(
      color: selected ? Colors.white : const Color(0xFF2B1C5E),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? Colors.white : Colors.white38,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? AppColors.deepIndigo : Colors.white,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.deepIndigo : Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
