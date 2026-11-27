import 'package:dio/dio.dart';

import '../error/exceptions.dart';

/// Exécute un appel Dio et convertit toute DioException en AppException.
Future<T> apiCall<T>(Future<T> Function() request) async {
  try {
    return await request();
  } on DioException catch (e) {
    throw mapDioException(e);
  }
}

/// Format d’erreur de l’API : { error: { code, message, details?, requestId } }
AppException mapDioException(DioException e) {
  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.connectionError:
      return const NetworkException();
    default:
      break;
  }

  final status = e.response?.statusCode;
  if (status == null) return const NetworkException();

  final body = e.response?.data;
  final error = body is Map ? body['error'] : null;
  final code = error is Map ? error['code'] as String? : null;
  final message = error is Map ? error['message'] as String? : null;

  switch (status) {
    case 401:
      return UnauthorizedException(message);
    case 403:
      return ForbiddenException(message);
    case 404:
      return NotFoundException(message);
    case 409:
      return ConflictException(message, code);
    case 422:
      return ValidationException(message, _fieldErrors(error));
    case 429:
      return ServerException(message ?? 'Trop de requêtes, réessayez plus tard.');
    default:
      return const ServerException();
  }
}

/// details: [{ location, path, message }] -> { path: message } (corps de requête).
Map<String, String> _fieldErrors(Object? error) {
  final details = error is Map ? error['details'] : null;
  if (details is! List) return const {};
  final result = <String, String>{};
  for (final item in details) {
    if (item is Map && item['location'] == 'body') {
      final path = item['path'] as String?;
      final message = item['message'] as String?;
      if (path != null && path.isNotEmpty && message != null) {
        result.putIfAbsent(path, () => message);
      }
    }
  }
  return result;
}
