import 'package:bloc_test/bloc_test.dart';
import 'package:eventpass/core/error/failure.dart';
import 'package:eventpass/core/result/result.dart';
import 'package:eventpass/features/auth/domain/entities/user.dart';
import 'package:eventpass/features/auth/domain/repositories/auth_repository.dart';
import 'package:eventpass/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late MockAuthRepository repository;

  const user = User(
    id: 'u1',
    name: 'Casimir',
    email: 'casimir@eventpass.test',
    role: UserRole.participant,
  );

  setUp(() => repository = MockAuthRepository());

  group('AuthBloc', () {
    blocTest<AuthBloc, AuthState>(
      'AuthStarted sans session -> unauthenticated',
      setUp: () => when(() => repository.restoreSession())
          .thenAnswer((_) async => const Success<User?>(null)),
      build: () => AuthBloc(repository),
      act: (bloc) => bloc.add(const AuthStarted()),
      expect: () => [const AuthState(status: AuthStatus.unauthenticated)],
    );

    blocTest<AuthBloc, AuthState>(
      'login réussi -> submitting puis authenticated',
      setUp: () => when(() => repository.login(
            email: any(named: 'email'),
            password: any(named: 'password'),
          )).thenAnswer((_) async => const Success(user)),
      build: () => AuthBloc(repository),
      act: (bloc) => bloc.add(
        const AuthLoginRequested(email: 'casimir@eventpass.test', password: 'secret1'),
      ),
      expect: () => [
        const AuthState(isSubmitting: true),
        const AuthState(status: AuthStatus.authenticated, user: user),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'login refusé -> la failure est exposée et l’utilisateur reste déconnecté',
      setUp: () => when(() => repository.login(
            email: any(named: 'email'),
            password: any(named: 'password'),
          )).thenAnswer((_) async => const Err<User>(UnauthorizedFailure())),
      build: () => AuthBloc(repository),
      act: (bloc) => bloc.add(
        const AuthLoginRequested(email: 'a@b.test', password: 'wrong'),
      ),
      expect: () => [
        const AuthState(isSubmitting: true),
        const AuthState(failure: UnauthorizedFailure()),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'logout -> unauthenticated',
      setUp: () => when(() => repository.logout()).thenAnswer((_) async {}),
      build: () => AuthBloc(repository),
      act: (bloc) => bloc.add(const AuthLogoutRequested()),
      expect: () => [const AuthState(status: AuthStatus.unauthenticated)],
    );
  });
}
