import '../error/exceptions.dart';
import '../error/failure.dart';
import 'result.dart';

/// Frontière unique exceptions -> Failure, utilisée par les repositories (data).
Future<Result<T>> guardResult<T>(Future<T> Function() action) async {
  try {
    return Success(await action());
  } on ValidationException catch (e) {
    return Err(ValidationFailure(
      e.message ?? 'Certaines données sont invalides.',
      fieldErrors: e.fieldErrors,
    ));
  } on UnauthorizedException catch (e) {
    return Err(e.message == null
        ? const UnauthorizedFailure()
        : UnauthorizedFailure(e.message!));
  } on ForbiddenException catch (e) {
    return Err(
        e.message == null ? const ForbiddenFailure() : ForbiddenFailure(e.message!));
  } on NotFoundException catch (e) {
    return Err(
        e.message == null ? const NotFoundFailure() : NotFoundFailure(e.message!));
  } on ConflictException catch (e) {
    return Err(ConflictFailure(e.message ?? 'Conflit avec l’état actuel.', code: e.code));
  } on NetworkException {
    return const Err(NetworkFailure());
  } on ServerException catch (e) {
    return Err(e.message == null ? const ServerFailure() : ServerFailure(e.message!));
  }
}
