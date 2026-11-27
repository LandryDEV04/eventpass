import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:eventpass/core/network/auth_interceptor.dart';
import 'package:eventpass/core/network/session_events.dart';
import 'package:eventpass/core/storage/token_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStorage implements TokenStorage {
  _MemoryStorage(this._tokens);

  AuthTokens? _tokens;

  @override
  Future<AuthTokens?> read() async => _tokens;

  @override
  Future<void> save(AuthTokens tokens) async => _tokens = tokens;

  @override
  Future<void> clear() async => _tokens = null;
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      _handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Map<String, dynamic> body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

void main() {
  late _MemoryStorage storage;
  late SessionEvents session;
  late Dio dio;
  late Dio refreshDio;
  late int refreshCalls;
  late int refreshStatus;

  setUp(() {
    storage = _MemoryStorage(
      const AuthTokens(accessToken: 'old', refreshToken: 'r1'),
    );
    session = SessionEvents();
    refreshCalls = 0;
    refreshStatus = 200;

    dio = Dio(BaseOptions(baseUrl: 'http://test'));
    refreshDio = Dio(BaseOptions(baseUrl: 'http://test'));

    // L’API ne répond 200 qu’avec le jeton « new ».
    dio.httpClientAdapter = _FakeAdapter((o) async {
      final authorized = o.headers['Authorization'] == 'Bearer new';
      return authorized
          ? _json(200, {'ok': true})
          : _json(401, {
              'error': {'code': 'TOKEN_INVALID', 'message': 'Jeton invalide'},
            });
    });
    refreshDio.httpClientAdapter = _FakeAdapter((o) async {
      refreshCalls++;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return refreshStatus == 200
          ? _json(200, {'accessToken': 'new', 'refreshToken': 'r2'})
          : _json(401, {
              'error': {'code': 'REFRESH_INVALID', 'message': 'Session expirée'},
            });
    });

    dio.interceptors.add(AuthInterceptor(
      dio: dio,
      refreshDio: refreshDio,
      storage: storage,
      sessionEvents: session,
    ));
  });

  test('trois requêtes en 401 simultanées ne déclenchent qu’un seul refresh',
      () async {
    final responses = await Future.wait([
      dio.get<dynamic>('/events'),
      dio.get<dynamic>('/events'),
      dio.get<dynamic>('/events'),
    ]);

    expect(responses.map((r) => r.statusCode), everyElement(200));
    expect(refreshCalls, 1);
    expect(
      await storage.read(),
      const AuthTokens(accessToken: 'new', refreshToken: 'r2'),
    );
  });

  test('refresh refusé : jetons effacés, session expirée signalée, 401 renvoyé',
      () async {
    refreshStatus = 401;
    var expired = false;
    final sub = session.expired.listen((_) => expired = true);

    await expectLater(
      dio.get<dynamic>('/events'),
      throwsA(isA<DioException>()
          .having((e) => e.response?.statusCode, 'status', 401)),
    );
    await Future<void>.delayed(Duration.zero);

    expect(await storage.read(), isNull);
    expect(expired, isTrue);
    expect(refreshCalls, 1);
    await sub.cancel();
  });
}
