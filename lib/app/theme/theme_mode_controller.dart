import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// L'endroit où l'app retient le thème choisi (Système, Clair ou Sombre).
///
/// C'est une interface : l'app utilise [SharedPreferencesThemeModeStore],
/// les tests un faux stockage en mémoire.
abstract interface class ThemeModeStore {
  Future<ThemeMode> load();
  Future<void> save(ThemeMode mode);
}

/// Retient le thème avec shared_preferences, un petit stockage clé-valeur
/// du téléphone. Rien de secret ici, donc pas besoin de chiffrement.
class SharedPreferencesThemeModeStore implements ThemeModeStore {
  SharedPreferencesThemeModeStore([SharedPreferencesAsync? preferences])
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _key = 'theme_mode';

  final SharedPreferencesAsync _preferences;

  @override
  Future<ThemeMode> load() async {
    try {
      final saved = await _preferences.getString(_key);
      for (final mode in ThemeMode.values) {
        if (mode.name == saved) {
          return mode;
        }
      }
    } on Exception {
      // Lecture impossible : on suit simplement le réglage du téléphone.
    }
    return ThemeMode.system;
  }

  @override
  Future<void> save(ThemeMode mode) async {
    try {
      await _preferences.setString(_key, mode.name);
    } on Exception {
      // Pas grave : le choix vaut pour cette fois, il ne sera pas retenu.
    }
  }
}

final themeModeStoreProvider = Provider<ThemeModeStore>(
  (ref) => SharedPreferencesThemeModeStore(),
);

/// Le thème lu au lancement (dans main.dart), avant d'afficher l'app :
/// ainsi l'écran ne change pas de couleur une fois ouvert.
final initialThemeModeProvider = Provider<ThemeMode>((ref) => ThemeMode.system);

/// Le thème choisi par l'utilisateur. `ThemeMode.system` suit le réglage
/// clair ou sombre du téléphone.
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(initialThemeModeProvider);

  Future<void> select(ThemeMode mode) async {
    if (mode == state) {
      return;
    }
    state = mode;
    await ref.read(themeModeStoreProvider).save(mode);
  }
}

final themeModeControllerProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);
