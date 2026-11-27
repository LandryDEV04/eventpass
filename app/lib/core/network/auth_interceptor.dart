import 'package:dio/dio.dart';

import '../storage/token_storage.dart';
import 'session_events.dart';

/// Ajoute le jeton d’accès et le rafraîchit automatiquement sur 401 (F6).
///
/// Le refresh token de l’API est À USAGE UNIQUE (rotation) : si trois requêtes
/// échouent en 401 en même temps, un seul refresh doit partir (single-flight),
/// les autres attendent son résultat puis rejouent leur requête.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required Dio dio,
    required Dio refreshDio,
    required TokenStorage storage,
    required SessionEvents sessionEvents,
  })  : _dio = dio,
        _refreshDio = refreshDio,
        _storage = storage,
        _session = sessionEvents;

  final Dio _dio; // client principal (pour rejouer la requête)
  final Dio _refreshDio; // client SANS ce interceptor (évite la récursion)
  final TokenStorage _storage;
  final SessionEvents _session;

  static const _publicPaths = {
    '/auth/login',
    '/auth/register',
    '/auth/refresh',
    '/auth/logout',
  };

  Future<bool>? _refreshing;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_publicPaths.contains(options.path)) {
      final tokens = await _storage.read();
      if (tokens != null) {
        options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    final isUnauthorized = err.response?.statusCode == 401;
    if (!isUnauthorized ||
        _publicPaths.contains(request.path) ||
        request.extra['retried'] == true) {
      return handler.next(err);
    }

    final current = await _storage.read();
    if (current == null) return handler.next(err);

    // Si le jeton envoyé n’est plus le jeton courant, un refresh vient déjà
    // d’avoir lieu : il suffit de rejouer, sans consommer un nouveau refresh.
    final sentWithCurrentToken =
        request.headers['Authorization'] == 'Bearer ${current.accessToken}';
    if (sentWithCurrentToken) {
      final ok = await (_refreshing ??=
          _refresh().whenComplete(() => _refreshing = null));
      if (!ok) return handler.next(err);
    }

    final fresh = await _storage.read();
    if (fresh == null) return handler.next(err);

    try {
      request.extra['retried'] = true;
      request.headers['Authorization'] = 'Bearer ${fresh.accessToken}';
      handler.resolve(await _dio.fetch<dynamic>(request));
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  Future<bool> _refresh() async {
    final tokens = await _storage.read();
    if (tokens == null) return false;
    try {
      final response = await _refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': tokens.refreshToken},
      );
      final data = response.data!;
      await _storage.save(AuthTokens(
        accessToken: data['accessToken'] as String,
        refreshToken: data['refreshToken'] as String,
      ));
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        // Refresh refusé (expiré, révoqué ou réutilisé) : la session est perdue.
        await _storage.clear();
        _session.notifyExpired();
      }
      // Autre cause (réseau, 5xx) : on garde les jetons, l’utilisateur pourra réessayer.
      return false;
    }
  }
}
