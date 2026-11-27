import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/auth_repository.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc(this._repository, {Stream<void>? sessionExpired})
      : super(const AuthState()) {
    // Refresh refusé par l’API : on revient à l’écran de connexion.
    _sessionSub = sessionExpired?.listen((_) => add(const AuthLogoutRequested()));
    on<AuthStarted>(_onStarted);
    // droppable : un double appui sur « Se connecter » n’envoie qu’une requête.
    on<AuthLoginRequested>(_onLogin, transformer: droppable());
    on<AuthRegisterRequested>(_onRegister, transformer: droppable());
    on<AuthLogoutRequested>(_onLogout);
    on<AuthErrorDismissed>(
      (event, emit) => emit(state.copyWith(clearFailure: true)),
    );
  }

  final AuthRepository _repository;
  StreamSubscription<void>? _sessionSub;

  @override
  Future<void> close() {
    _sessionSub?.cancel();
    return super.close();
  }

  Future<void> _onStarted(AuthStarted event, Emitter<AuthState> emit) async {
    final result = await _repository.restoreSession();
    switch (result) {
      case Success(:final value) when value != null:
        emit(AuthState(status: AuthStatus.authenticated, user: value));
      case Success():
      case Err():
        emit(const AuthState(status: AuthStatus.unauthenticated));
    }
  }

  Future<void> _onLogin(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(isSubmitting: true, clearFailure: true));
    final result = await _repository.login(
      email: event.email,
      password: event.password,
    );
    _handleSubmitResult(result, emit);
  }

  Future<void> _onRegister(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(isSubmitting: true, clearFailure: true));
    final result = await _repository.register(
      name: event.name,
      email: event.email,
      password: event.password,
      requestedRole: event.requestedRole,
    );
    _handleSubmitResult(result, emit);
  }

  Future<void> _onLogout(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await _repository.logout();
    emit(const AuthState(status: AuthStatus.unauthenticated));
  }

  void _handleSubmitResult(Result<User> result, Emitter<AuthState> emit) {
    switch (result) {
      case Success(:final value):
        emit(state.copyWith(
          status: AuthStatus.authenticated,
          user: value,
          isSubmitting: false,
        ));
      case Err(:final failure):
        emit(state.copyWith(isSubmitting: false, failure: failure));
    }
  }
}
