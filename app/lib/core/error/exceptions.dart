/// Exceptions techniques levées par les data sources (couche data uniquement).
sealed class AppException implements Exception {
  const AppException([this.message]);

  final String? message;
}

final class NetworkException extends AppException {
  const NetworkException([super.message]);
}

final class UnauthorizedException extends AppException {
  const UnauthorizedException([super.message]);
}

final class ForbiddenException extends AppException {
  const ForbiddenException([super.message]);
}

final class NotFoundException extends AppException {
  const NotFoundException([super.message]);
}

final class ConflictException extends AppException {
  const ConflictException([super.message, this.code]);

  final String? code;
}

final class ServerException extends AppException {
  const ServerException([super.message]);
}

final class ValidationException extends AppException {
  const ValidationException([super.message, this.fieldErrors = const {}]);

  final Map<String, String> fieldErrors;
}
