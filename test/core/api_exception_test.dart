import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';

void main() {
  final request = RequestOptions(path: '/login');

  DioException badResponse(int status, Object? data) =>
      DioException.badResponse(
        statusCode: status,
        requestOptions: request,
        response: Response<Object?>(
          requestOptions: request,
          statusCode: status,
          data: data,
        ),
      );

  test('serveur injoignable : message de l’app sur la connexion', () {
    final error = ApiException.fromDio(
      DioException(
        requestOptions: request,
        type: DioExceptionType.connectionError,
      ),
    );
    expect(error.kind, ApiErrorKind.network);
    expect(error.message, ApiException.networkMessage);
    expect(error.isConnectivityProblem, isTrue);
  });

  test('délai dépassé : message de l’app sur la lenteur', () {
    final error = ApiException.fromDio(
      DioException(
        requestOptions: request,
        type: DioExceptionType.receiveTimeout,
      ),
    );
    expect(error.kind, ApiErrorKind.timeout);
    expect(error.message, ApiException.timeoutMessage);
    expect(error.isConnectivityProblem, isTrue);
  });

  test('erreur du serveur avec message : affiché tel quel', () {
    final error = ApiException.fromDio(
      badResponse(401, {'message': 'Identifiants invalides.'}),
    );
    expect(error.kind, ApiErrorKind.server);
    expect(error.statusCode, 401);
    expect(error.message, 'Identifiants invalides.');
    expect(error.isUnauthorized, isTrue);
    expect(error.isConnectivityProblem, isFalse);
  });

  test('erreur de validation (422) : erreurs rangées par champ', () {
    final error = ApiException.fromDio(
      badResponse(422, {
        'message': 'Le champ e-mail est invalide. (and 1 more error)',
        'errors': {
          'email': ['Le champ e-mail est invalide.'],
          'password': ['Le mot de passe est obligatoire.'],
        },
      }),
    );
    expect(error.statusCode, 422);
    expect(error.fieldError('email'), 'Le champ e-mail est invalide.');
    expect(error.fieldError('password'), 'Le mot de passe est obligatoire.');
    expect(error.fieldError('name'), isNull);
  });

  test('réponse sans message (page HTML) : message de l’app avec le code', () {
    final error = ApiException.fromDio(
      badResponse(500, '<html>Server Error</html>'),
    );
    expect(error.statusCode, 500);
    expect(error.message, 'Erreur du serveur (code 500). Réessayez plus tard.');
    expect(error.fieldErrors, isEmpty);
  });

  test('requête annulée : message dédié', () {
    final error = ApiException.fromDio(
      DioException(requestOptions: request, type: DioExceptionType.cancel),
    );
    expect(error.kind, ApiErrorKind.unexpected);
    expect(error.message, 'La requête a été annulée.');
  });
}
