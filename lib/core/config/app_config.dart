import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/config/restaurant_settings.dart';

/// Réglages de l'app fournis au lancement, jamais écrits en dur dans le code.
///
/// On les passe avec `--dart-define`, ou plus simplement avec
/// `--dart-define-from-file=config/dev.json` (modèle : config/dev.example.json).
/// Ainsi, l'adresse du serveur peut changer (émulateur, vrai téléphone,
/// production) sans modifier une seule ligne de code.
class AppConfig {
  const AppConfig({
    required this.apiBaseUrl,
    this.reverb = const ReverbConfig(),
    this.restaurant = const RestaurantSettings.fromEnvironment(),
  });

  /// Lit les valeurs données au lancement (`flutter run`, `flutter build`).
  ///
  /// `String.fromEnvironment` doit être appelé dans un contexte `const` :
  /// la valeur est figée au moment de la compilation.
  factory AppConfig.fromEnvironment() {
    return const AppConfig(
      apiBaseUrl: String.fromEnvironment('API_BASE_URL'),
      reverb: ReverbConfig(
        host: String.fromEnvironment('REVERB_HOST'),
        port: int.fromEnvironment('REVERB_PORT', defaultValue: 8080),
        scheme: String.fromEnvironment('REVERB_SCHEME', defaultValue: 'ws'),
        appKey: String.fromEnvironment('REVERB_APP_KEY'),
      ),
    );
  }

  /// Réglages du temps réel (facultatifs : sans eux, l'app fonctionne,
  /// mais les listes ne se mettent à jour qu'en les tirant vers le bas).
  final ReverbConfig reverb;

  /// Devise des prix, autre devise acceptée et fuseau horaire du
  /// restaurant (RESTAURANT_CURRENCY, RESTAURANT_OTHER_CURRENCY,
  /// RESTAURANT_TIMEZONE) : le dernier recours, quand ni l'API ni le cache
  /// ne les ont donnés (voir lib/features/restaurant).
  final RestaurantSettings restaurant;

  /// Hôte du serveur Reverb : REVERB_HOST, ou à défaut celui de l'API.
  String get reverbHost {
    if (reverb.host.isNotEmpty) {
      return reverb.host;
    }
    return Uri.tryParse(apiBaseUrl)?.host ?? '';
  }

  /// Vrai si le temps réel peut être utilisé.
  bool get realtimeEnabled => reverb.appKey.isNotEmpty && reverbHost.isNotEmpty;

  /// Adresse de l'API, par exemple `http://10.0.2.2:8000/api/v1`
  /// depuis l'émulateur Android.
  final String apiBaseUrl;

  /// Les problèmes de configuration, en français. Liste vide si tout va bien.
  List<String> get problems => [..._apiProblems, ...restaurant.problems];

  List<String> get _apiProblems {
    if (apiBaseUrl.isEmpty) {
      return const ['API_BASE_URL n’est pas renseignée.'];
    }
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      return [
        'API_BASE_URL n’est pas une adresse http(s) valide : $apiBaseUrl',
      ];
    }
    return const [];
  }

  /// Vrai si l'app a tout ce qu'il lui faut pour démarrer.
  bool get isValid => problems.isEmpty;
}

/// Fournit la configuration à toute l'app. Les tests la remplacent.
final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);

/// Réglages du serveur WebSocket Reverb (protocole Pusher).
///
/// REVERB_APP_KEY est la clé *publique* de Reverb (elle voyage dans
/// l'adresse WebSocket). La clé secrète, REVERB_APP_SECRET, reste sur le
/// serveur et n'a jamais sa place dans l'app.
class ReverbConfig {
  const ReverbConfig({
    this.host = '',
    this.port = 8080,
    this.scheme = 'ws',
    this.appKey = '',
  });

  final String host;
  final int port;

  /// ws (non chiffré, développement) ou wss (chiffré, production). Les
  /// valeurs http et https du .env de Laravel sont aussi acceptées.
  final String scheme;
  final String appKey;

  /// Le schéma WebSocket : https ou wss donnent wss, le reste ws.
  String get webSocketScheme =>
      scheme == 'https' || scheme == 'wss' ? 'wss' : 'ws';
}
