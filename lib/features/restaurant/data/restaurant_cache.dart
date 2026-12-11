import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// L'endroit où l'app garde la dernière réponse de GET /restaurant, pour
/// afficher les bons réglages même quand le serveur ne répond pas.
///
/// C'est une interface : l'app utilise [SharedPreferencesRestaurantCache],
/// les tests un faux cache en mémoire.
abstract interface class RestaurantCache {
  /// La dernière réponse enregistrée (l'objet `data`), ou `null`.
  Future<Map<String, dynamic>?> load();

  Future<void> save(Map<String, dynamic> data);
}

/// Garde la réponse avec shared_preferences, en texte JSON, sur cet
/// appareil. Rien de secret : ce sont les informations publiques du
/// restaurant (nom, adresse, devise…).
class SharedPreferencesRestaurantCache implements RestaurantCache {
  SharedPreferencesRestaurantCache([SharedPreferencesAsync? preferences])
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _key = 'restaurant.infos';

  final SharedPreferencesAsync _preferences;

  @override
  Future<Map<String, dynamic>?> load() async {
    try {
      final text = await _preferences.getString(_key);
      if (text == null) {
        return null;
      }
      final decoded = jsonDecode(text);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on Exception {
      // Lecture impossible ou texte abîmé : comme s'il n'y avait pas de
      // cache. La configuration de l'app prendra le relais.
      return null;
    }
  }

  @override
  Future<void> save(Map<String, dynamic> data) async {
    try {
      await _preferences.setString(_key, jsonEncode(data));
    } on Exception {
      // Pas grave : les réglages valent pour cette session, ils seront
      // relus à la prochaine connexion.
    }
  }
}
