import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/user.dart';
import '../bloc/auth_bloc.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  UserRole? _requestedRole;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    context.read<AuthBloc>().add(const AuthErrorDismissed());
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(AuthRegisterRequested(
          name: _name.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
          requestedRole: _requestedRole,
        ));
  }

  @override
  Widget build(BuildContext context) {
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
                    return Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Créer un compte',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Rejoignez les événements du campus EventPass',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white70, fontSize: 14),
                          ),
                          const SizedBox(height: 24),
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextFormField(
                                  controller: _name,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor:
                                        Colors.white.withValues(alpha: 0.08),
                                    prefixIcon: const Icon(Icons.badge_outlined,
                                        color: Colors.white70),
                                    labelText: 'Nom complet',
                                    labelStyle:
                                        const TextStyle(color: Colors.white70),
                                    errorText: fieldErrors['name'],
                                  ),
                                  validator: (v) =>
                                      (v == null || v.trim().length < 2)
                                          ? 'Saisissez votre nom'
                                          : null,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _email,
                                  keyboardType: TextInputType.emailAddress,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor:
                                        Colors.white.withValues(alpha: 0.08),
                                    prefixIcon: const Icon(Icons.email_outlined,
                                        color: Colors.white70),
                                    labelText: 'E-mail',
                                    labelStyle:
                                        const TextStyle(color: Colors.white70),
                                    errorText: fieldErrors['email'],
                                  ),
                                  validator: (v) =>
                                      (v == null || !v.contains('@'))
                                          ? 'Saisissez une adresse e-mail valide'
                                          : null,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _password,
                                  obscureText: _obscurePassword,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor:
                                        Colors.white.withValues(alpha: 0.08),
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
                                    labelText:
                                        'Mot de passe (10 caractères min.)',
                                    labelStyle:
                                        const TextStyle(color: Colors.white70),
                                    errorText: fieldErrors['password'],
                                  ),
                                  validator: (v) {
                                    final value = v ?? '';
                                    if (value.length < 10) {
                                      return '10 caractères minimum';
                                    }
                                    if (!RegExp(r'[a-zA-Z]').hasMatch(value) ||
                                        !RegExp(r'\d').hasMatch(value)) {
                                      return 'Doit contenir une lettre et un chiffre';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'Rôle demandé (accord admin requis pour Organisateur/Staff)',
                                  style: TextStyle(
                                      color: Colors.white70, fontSize: 12),
                                ),
                                const SizedBox(height: 8),
                                SegmentedButton<UserRole>(
                                  segments: const [
                                    ButtonSegment(
                                      value: UserRole.participant,
                                      label: Text('Participant'),
                                      icon: Icon(Icons.person_outline, size: 16),
                                    ),
                                    ButtonSegment(
                                      value: UserRole.organizer,
                                      label: Text('Organisateur'),
                                      icon: Icon(Icons.event_available_outlined,
                                          size: 16),
                                    ),
                                    ButtonSegment(
                                      value: UserRole.staff,
                                      label: Text('Staff'),
                                      icon: Icon(Icons.qr_code_scanner,
                                          size: 16),
                                    ),
                                  ],
                                  selected: {
                                    _requestedRole ?? UserRole.participant
                                  },
                                  style: SegmentedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2B1C5E),
                                    foregroundColor: Colors.white,
                                    selectedForegroundColor:
                                        AppColors.deepIndigo,
                                    selectedBackgroundColor: Colors.white,
                                    side: const BorderSide(color: Colors.white38),
                                  ),
                                  onSelectionChanged: (set) {
                                    final chosen = set.first;
                                    setState(() {
                                      _requestedRole =
                                          chosen == UserRole.participant
                                              ? null
                                              : chosen;
                                    });
                                  },
                                ),
                                if (_requestedRole != null) ...[
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColors.warningAmber
                                          .withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: AppColors.warningAmber
                                            .withValues(alpha: 0.6),
                                      ),
                                    ),
                                    child: Text(
                                      'Votre compte sera créé comme Participant. Un administrateur devra approuver votre demande (${_requestedRole == UserRole.organizer ? 'Organisateur' : 'Staff'}).',
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 12),
                                    ),
                                  ),
                                ],
                                if (state.failure != null &&
                                    fieldErrors.isEmpty) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColors.dangerRed
                                          .withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      state.failure!.message,
                                      style: const TextStyle(color: Colors.white),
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
                                      : const Text('S’inscrire'),
                                ),
                                const SizedBox(height: 6),
                                TextButton(
                                  onPressed: () => context.go('/login'),
                                  child: const Text(
                                    'J’ai déjà un compte',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                ),
                              ],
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
