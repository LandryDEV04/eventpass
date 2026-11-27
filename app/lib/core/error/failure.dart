import 'package:equatable/equatable.dart';

/// Échecs « métier » vus par le domain et la présentation.
/// Les exceptions techniques sont transformées en Failure une seule fois,
/// à la frontière de la couche data (voir guard_result.dart).
sealed class Failure extends Equatable {
  const Failure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

final class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'Pas de connexion réseau.']);
}

final class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure(
      [super.message = 'Identifiants invalides ou session expirée.']);
}

final class ForbiddenFailure extends Failure {
  const ForbiddenFailure([super.message = 'Action non autorisée.']);
}

final class NotFoundFailure extends Failure {
  const NotFoundFailure([super.message = 'Ressource introuvable.']);
}

/// 409 : `code` est le code stable de l’API (ex. ALREADY_REGISTERED).
final class ConflictFailure extends Failure {
  const ConflictFailure(super.message, {this.code});

  final String? code;

  @override
  List<Object?> get props => [message, code];
}

final class ServerFailure extends Failure {
  const ServerFailure(
      [super.message = 'Erreur du serveur. Réessayez plus tard.']);
}

/// Erreur 422 : `fieldErrors` associe un nom de champ à son message.
final class ValidationFailure extends Failure {
  const ValidationFailure(super.message, {this.fieldErrors = const {}});

  final Map<String, String> fieldErrors;

  @override
  List<Object?> get props => [message, fieldErrors];
}
