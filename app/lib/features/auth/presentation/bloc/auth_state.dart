part of 'auth_bloc.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

final class AuthState extends Equatable {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.isSubmitting = false,
    this.failure,
  });

  final AuthStatus status;
  final User? user;
  final bool isSubmitting;
  final Failure? failure;

  /// Erreurs 422 par champ, à afficher sous les champs du formulaire (F10).
  Map<String, String> get fieldErrors => switch (failure) {
        ValidationFailure(:final fieldErrors) => fieldErrors,
        _ => const {},
      };

  AuthState copyWith({
    AuthStatus? status,
    User? user,
    bool? isSubmitting,
    Failure? failure,
    bool clearFailure = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }

  @override
  List<Object?> get props => [status, user, isSubmitting, failure];
}
