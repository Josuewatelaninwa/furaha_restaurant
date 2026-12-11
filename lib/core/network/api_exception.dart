import 'package:dio/dio.dart';

/// Les grandes familles d'erreurs, pour choisir la réaction de l'app.
enum ApiErrorKind {
  /// Le serveur n'a pas pu être joint (Wi-Fi coupé, serveur éteint…).
  network,

  /// Le serveur a mis trop de temps à répondre.
  timeout,

  /// Le serveur a répondu avec un code d'erreur (401, 403, 422, 429, 500…).
  server,

  /// Réponse impossible à comprendre, ou erreur imprévue.
  unexpected,
}

/// Une erreur d'API transformée en message lisible.
///
/// Règle du projet : quand le serveur envoie un `message`, on l'affiche tel
/// quel. L'app n'écrit son propre texte que si le serveur n'en a donné aucun
/// (coupure réseau, délai dépassé, page d'erreur qui n'est pas du JSON…).
class ApiException implements Exception {
  const ApiException({
    required this.message,
    required this.kind,
    this.statusCode,
    this.fieldErrors = const {},
  });

  /// Convertit une erreur de dio (le client HTTP) en [ApiException].
  factory ApiException.fromDio(DioException error) {
    return switch (error.type) {
      DioExceptionType.connectionError => const ApiException(
        kind: ApiErrorKind.network,
        message: networkMessage,
      ),
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.transformTimeout => const ApiException(
        kind: ApiErrorKind.timeout,
        message: timeoutMessage,
      ),
      DioExceptionType.badCertificate => const ApiException(
        kind: ApiErrorKind.network,
        message:
            'Connexion refusée : le certificat du serveur n’est pas valide.',
      ),
      DioExceptionType.badResponse => ApiException._fromResponse(
        error.response,
      ),
      DioExceptionType.cancel => const ApiException(
        kind: ApiErrorKind.unexpected,
        message: 'La requête a été annulée.',
      ),
      DioExceptionType.unknown => const ApiException(
        kind: ApiErrorKind.unexpected,
        message: unexpectedMessage,
      ),
    };
  }

  /// Lit `{message}` et, pour une erreur 422, `{errors: {champ: [messages]}}`.
  factory ApiException._fromResponse(Response<dynamic>? response) {
    final status = response?.statusCode;
    final data = response?.data;
    String? serverMessage;
    final fieldErrors = <String, List<String>>{};

    if (data is Map) {
      final message = data['message'];
      if (message is String && message.trim().isNotEmpty) {
        serverMessage = message;
      }
      final errors = data['errors'];
      if (errors is Map) {
        for (final entry in errors.entries) {
          final messages = entry.value;
          if (messages is List) {
            fieldErrors['${entry.key}'] = [
              for (final item in messages) '$item',
            ];
          }
        }
      }
    }

    return ApiException(
      kind: ApiErrorKind.server,
      statusCode: status,
      message: serverMessage ?? _fallbackMessage(status),
      fieldErrors: fieldErrors,
    );
  }

  /// Le texte de l'app quand une erreur arrive sans message : en pratique,
  /// une page d'erreur d'un intermédiaire (proxy, hébergeur), car le
  /// backend répond toujours `{message}` en français (404, 405, 429, 500).
  static String _fallbackMessage(int? status) => switch (status) {
    404 => 'Élément introuvable sur le serveur. Il a peut-être été supprimé.',
    429 => 'Trop de tentatives. Patientez un instant, puis réessayez.',
    _ =>
      'Erreur du serveur${status == null ? '' : ' (code $status)'}. '
          'Réessayez plus tard.',
  };

  /// Messages de l'app, utilisés seulement quand le serveur n'a rien dit.
  static const networkMessage =
      'Impossible de joindre le serveur. Vérifiez la connexion Wi-Fi '
      'et que le serveur est démarré.';
  static const timeoutMessage =
      'Le serveur met trop de temps à répondre. Réessayez.';
  static const unexpectedMessage =
      'Une erreur inattendue est survenue. Réessayez.';
  static const unexpectedResponseMessage =
      'Réponse inattendue du serveur. Réessayez plus tard.';

  /// Le message à afficher à l'utilisateur.
  final String message;

  /// La famille d'erreur (réseau, délai, serveur, imprévue).
  final ApiErrorKind kind;

  /// Le code HTTP, s'il y a eu une réponse (401, 403, 409, 422, 429, 500…).
  final int? statusCode;

  /// Erreurs de validation par champ (réponse 422), par exemple
  /// `{'email': ['L’adresse e-mail doit être valide.']}`.
  final Map<String, List<String>> fieldErrors;

  /// Vrai si le serveur refuse le token (session expirée ou révoquée).
  bool get isUnauthorized => statusCode == 401;

  /// Vrai si le serveur n'a pas pu être joint ou n'a pas répondu à temps.
  bool get isConnectivityProblem =>
      kind == ApiErrorKind.network || kind == ApiErrorKind.timeout;

  /// Premier message d'erreur pour un champ (ex. `'email'`), ou `null`.
  String? fieldError(String field) {
    final messages = fieldErrors[field];
    return (messages == null || messages.isEmpty) ? null : messages.first;
  }

  @override
  String toString() => 'ApiException($statusCode, $kind): $message';
}
