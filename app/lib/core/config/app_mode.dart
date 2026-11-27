import 'package:flutter/foundation.dart';

import 'env.dart';

/// Permet de basculer entre l'API réelle et le mode démo (FakeCampusStore)
/// sans redémarrer l'application (utile quand l'API locale n'est pas lancée).
class AppModeController extends ChangeNotifier {
  AppModeController() : _useFake = Env.useFake;

  bool _useFake;

  bool get useFake => _useFake;

  void setUseFake(bool value) {
    if (_useFake == value) return;
    _useFake = value;
    notifyListeners();
  }
}
