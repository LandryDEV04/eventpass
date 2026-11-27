/// Configuration injectée à la compilation (exigence F13), jamais en dur.
///
/// Émulateur Android :  flutter run --dart-define=API_URL=http://10.0.2.2:3000
/// Vrai téléphone USB : adb reverse tcp:3000 tcp:3000
///                      flutter run --dart-define=API_URL=http://localhost:3000
/// Sans API (données factices) : --dart-define=USE_FAKE=true
abstract final class Env {
  static const apiBaseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://10.0.2.2:3000',
  );
  static const useFake = bool.fromEnvironment('USE_FAKE');
}
