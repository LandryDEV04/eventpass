import 'package:dio/dio.dart';

import '../config/env.dart';
import '../storage/token_storage.dart';
import 'auth_interceptor.dart';
import 'session_events.dart';

/// Client HTTP unique de l’application. L’URL vient de --dart-define (F13).
class ApiClient {
  ApiClient({
    required TokenStorage tokenStorage,
    required SessionEvents sessionEvents,
  }) {
    BaseOptions options() => BaseOptions(
          baseUrl: '${Env.apiBaseUrl}/api/v1',
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 15),
          headers: {'Accept': 'application/json'},
        );

    dio = Dio(options());
    final refreshDio = Dio(options());
    dio.interceptors.add(AuthInterceptor(
      dio: dio,
      refreshDio: refreshDio,
      storage: tokenStorage,
      sessionEvents: sessionEvents,
    ));
  }

  late final Dio dio;
}
