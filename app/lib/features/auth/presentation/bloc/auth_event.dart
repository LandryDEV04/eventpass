part of 'auth_bloc.dart';

sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

final class AuthStarted extends AuthEvent {
  const AuthStarted();
}

final class AuthLoginRequested extends AuthEvent {
  const AuthLoginRequested({required this.email, required this.password});

  final String email;
  final String password;

  @override
  List<Object?> get props => [email, password];
}

final class AuthRegisterRequested extends AuthEvent {
  const AuthRegisterRequested({
    required this.name,
    required this.email,
    required this.password,
    this.requestedRole,
  });

  final String name;
  final String email;
  final String password;
  final UserRole? requestedRole;

  @override
  List<Object?> get props => [name, email, password, requestedRole];
}

final class AuthLogoutRequested extends AuthEvent {
  const AuthLogoutRequested();
}

/// Efface l’erreur affichée (ex. en passant de « connexion » à « inscription »).
final class AuthErrorDismissed extends AuthEvent {
  const AuthErrorDismissed();
}
