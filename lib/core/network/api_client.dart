import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/config/app_config.dart';
import 'package:furaha_restaurant/core/storage/token_storage.dart';

/// Petit « drapeau » levé par le client HTTP quand le serveur répond 401 à une
/// requête qui contenait un token (session expirée ou révoquée).
///
/// La session (lib/features/auth) l'écoute pour renvoyer vers la connexion.
/// Grâce à lui, le dossier core n'a pas besoin de connaître le dossier features.
class UnauthorizedSignal extends ChangeNotifier {
  void raise() => notifyListeners();
}

final unauthorizedSignalProvider = Provider<UnauthorizedSignal>((ref) {
  final signal = UnauthorizedSignal();
  ref.onDispose(signal.dispose);
  return signal;
});

/// Permet aux tests de remplacer le vrai réseau par un faux serveur.
/// `null` = le vrai réseau (adaptateur par défaut de dio).
final httpClientAdapterProvider = Provider<HttpClientAdapter?>((ref) => null);

/// Le client HTTP (dio) partagé par toute l'app.
///
/// - adresse de base : API_BASE_URL (par exemple http://10.0.2.2:8000/api/v1) ;
/// - en-tête `Accept: application/json`, pour que Laravel réponde toujours
///   en JSON, même en cas d'erreur ;
/// - le token est ajouté automatiquement par [AuthInterceptor].
final dioProvider = Provider<Dio>((ref) {
  final config = ref.watch(appConfigProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: config.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      sendTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 20),
      headers: const {'Accept': 'application/json'},
    ),
  );

  final adapter = ref.watch(httpClientAdapterProvider);
  if (adapter != null) {
    dio.httpClientAdapter = adapter;
  }

  dio.interceptors.add(
    AuthInterceptor(
      session: ref.watch(sessionHolderProvider),
      unauthorized: ref.watch(unauthorizedSignalProvider),
    ),
  );

  ref.onDispose(dio.close);
  return dio;
});

/// Un « intercepteur » est du code que dio exécute autour de chaque requête.
///
/// Celui-ci :
/// 1. ajoute `Authorization: Bearer TOKEN` quand une session est ouverte ;
/// 2. lève le [UnauthorizedSignal] quand le serveur répond 401 à une requête
///    qui contenait un token. Un 401 sur /login (« Identifiants invalides. »)
///    ne le lève pas, puisqu'aucun token n'a été envoyé.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this.session, required this.unauthorized});

  final SessionHolder session;
  final UnauthorizedSignal unauthorized;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = session.current?.token;
    if (token != null && !options.headers.containsKey('Authorization')) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final sentWithToken = err.requestOptions.headers.containsKey(
      'Authorization',
    );
    if (err.response?.statusCode == 401 && sentWithToken) {
      unauthorized.raise();
    }
    handler.next(err);
  }
}
