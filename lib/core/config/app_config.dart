import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Réglages de l'app fournis au lancement, jamais écrits en dur dans le code.
///
/// On les passe avec `--dart-define`, ou plus simplement avec
/// `--dart-define-from-file=config/dev.json` (modèle : config/dev.example.json).
/// Ainsi, l'adresse du serveur peut changer (émulateur, vrai téléphone,
/// production) sans modifier une seule ligne de code.
class AppConfig {
  const AppConfig({required this.apiBaseUrl});

  /// Lit les valeurs données au lancement (`flutter run`, `flutter build`).
  ///
  /// `String.fromEnvironment` doit être appelé dans un contexte `const` :
  /// la valeur est figée au moment de la compilation.
  factory AppConfig.fromEnvironment() {
    return const AppConfig(apiBaseUrl: String.fromEnvironment('API_BASE_URL'));
  }

  /// Adresse de l'API, par exemple `http://10.0.2.2:8000/api/v1`
  /// depuis l'émulateur Android.
  final String apiBaseUrl;

  /// Les problèmes de configuration, en français. Liste vide si tout va bien.
  List<String> get problems {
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
