import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:furaha_restaurant/app/theme/theme_mode_controller.dart';
import 'package:furaha_restaurant/core/config/app_config.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/storage/token_storage.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:material_ui/material_ui.dart';

// Faux objets partagés par les tests. Ils remplacent le réseau et les
// stockages du téléphone : les tests sont rapides, et ne dépendent ni du
// backend ni d'un appareil.

/// Configuration valable pour les tests. Aucune requête ne part vraiment :
/// le [FakeServer] répond à la place du réseau.
const testConfig = AppConfig(apiBaseUrl: 'http://api.test/api/v1');

/// Instant fixe des tests : le 3 décembre 2026 à 9 h (UTC).
final testNow = DateTime.utc(2026, 12, 3, 9);

/// Session valable jusqu'à 21 h (12 h de validité, comme l'API).
final validSession = StoredSession(
  token: 'token-enregistre',
  expiresAt: DateTime.utc(2026, 12, 3, 21),
);

/// Session expirée depuis 8 h.
final expiredSession = StoredSession(
  token: 'token-expire',
  expiresAt: DateTime.utc(2026, 12, 3, 8),
);

/// Utilisateur au format de l'API (`/login` et `/me`).
Map<String, dynamic> userJson({
  int id = 1,
  String name = 'Amani Test',
  String email = 'amani@furaha.test',
  String role = 'serveur',
  bool actif = true,
}) => {'id': id, 'name': name, 'email': email, 'role': role, 'actif': actif};

/// Réponse de `POST /login` au format de l'API.
Map<String, dynamic> loginJson({String role = 'serveur'}) => {
  'token': 'token-test',
  'expires_at': '2026-12-03T21:00:00+00:00',
  'user': userJson(role: role),
};

/// Faux stockage du token, en mémoire.
class FakeTokenStorage implements TokenStorage {
  FakeTokenStorage([this.session]);

  StoredSession? session;

  /// Simule un stockage chiffré en panne.
  bool failOnSave = false;

  @override
  Future<StoredSession?> read() async => session;

  @override
  Future<void> save(StoredSession value) async {
    if (failOnSave) {
      throw Exception('Stockage chiffré indisponible');
    }
    session = value;
  }

  @override
  Future<void> clear() async => session = null;
}

/// Faux stockage du thème, en mémoire.
class FakeThemeModeStore implements ThemeModeStore {
  ThemeMode? saved;

  @override
  Future<ThemeMode> load() async => saved ?? ThemeMode.system;

  @override
  Future<void> save(ThemeMode mode) async => saved = mode;
}

/// Réponse préparée pour le [FakeServer].
class FakeResponse {
  const FakeResponse(this.statusCode, [this.body, this.delay])
    : networkError = false;

  /// Simule un serveur injoignable (Wi-Fi coupé, serveur éteint).
  const FakeResponse.networkError()
    : statusCode = 0,
      body = null,
      delay = null,
      networkError = true;

  final int statusCode;
  final Object? body;

  /// Temps de réponse simulé (par défaut : immédiat).
  final Duration? delay;
  final bool networkError;
}

/// Faux serveur HTTP. Branché dans dio à la place du réseau, il renvoie les
/// réponses préparées avec [on] et note chaque requête reçue.
class FakeServer implements HttpClientAdapter {
  final _routes = <String, FakeResponse>{};

  /// Toutes les requêtes reçues, dans l'ordre.
  final requests = <RequestOptions>[];

  /// Prépare la réponse à `METHODE /chemin`, par exemple `on('GET', '/me', …)`.
  void on(String method, String path, FakeResponse response) {
    _routes['$method $path'] = response;
  }

  /// Les requêtes reçues pour une route.
  List<RequestOptions> requestsTo(String method, String path) => [
    for (final request in requests)
      if (request.method == method && request.path == path) request,
  ];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final response =
        _routes['${options.method} ${options.path}'] ??
        const FakeResponse(404, {'message': 'Route inconnue du faux serveur.'});
    final delay = response.delay;
    if (delay != null) {
      await Future<void>.delayed(delay);
    }
    if (response.networkError) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'Faux serveur injoignable',
      );
    }
    return ResponseBody.fromString(
      jsonEncode(response.body ?? const <String, dynamic>{}),
      response.statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Les remplacements communs aux tests : configuration, faux serveur,
/// faux stockages et heure fixe.
List<Override> testOverrides({
  required FakeServer server,
  required FakeTokenStorage storage,
  FakeThemeModeStore? themeStore,
  AppConfig config = testConfig,
}) => [
  appConfigProvider.overrideWithValue(config),
  httpClientAdapterProvider.overrideWithValue(server),
  tokenStorageProvider.overrideWithValue(storage),
  themeModeStoreProvider.overrideWithValue(themeStore ?? FakeThemeModeStore()),
  clockProvider.overrideWithValue(() => testNow),
];
