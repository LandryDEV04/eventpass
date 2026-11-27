import 'dart:async';

/// Prévient l’application que la session n’est plus récupérable
/// (refresh refusé) : l’AuthBloc écoute et renvoie vers la connexion.
class SessionEvents {
  final _controller = StreamController<void>.broadcast();

  Stream<void> get expired => _controller.stream;

  void notifyExpired() => _controller.add(null);
}
