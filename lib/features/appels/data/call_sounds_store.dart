import 'package:shared_preferences/shared_preferences.dart';

/// L'endroit où l'app retient le réglage « Sons des appels ».
///
/// C'est une interface : l'app utilise [SharedPreferencesCallSoundsStore],
/// les tests un faux stockage en mémoire.
abstract interface class CallSoundsStore {
  /// `true` si les sons sont activés (c'est le cas par défaut).
  Future<bool> load();
  Future<void> save({required bool enabled});
}

/// Retient le réglage avec shared_preferences, sur cet appareil (il vaut
/// pour tous les comptes qui s'y connectent).
class SharedPreferencesCallSoundsStore implements CallSoundsStore {
  SharedPreferencesCallSoundsStore([SharedPreferencesAsync? preferences])
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _key = 'appels.sons_actives';

  final SharedPreferencesAsync _preferences;

  @override
  Future<bool> load() async {
    try {
      return await _preferences.getBool(_key) ?? true;
    } on Exception {
      // Lecture impossible : les sons restent activés, comme par défaut.
      return true;
    }
  }

  @override
  Future<void> save({required bool enabled}) async {
    try {
      await _preferences.setBool(_key, enabled);
    } on Exception {
      // Pas grave : le choix vaut pour cette fois, il ne sera pas retenu.
    }
  }
}
