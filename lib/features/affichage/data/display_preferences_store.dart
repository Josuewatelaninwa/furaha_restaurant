import 'package:furaha_restaurant/features/affichage/domain/display_mode.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// L'endroit où l'app retient les présentations choisies.
///
/// C'est une interface : l'app utilise [SharedPreferencesDisplayStore],
/// les tests un faux stockage en mémoire. Le jour où l'API saura garder
/// ces préférences (DEMANDE AU BACKEND n° 5), il suffira d'écrire une
/// autre implémentation : les écrans ne changeront pas.
abstract interface class DisplayPreferencesStore {
  Future<DisplayPreferences> load();

  /// Retient (ou oublie, si [mode] est `null`) le choix d'une personne.
  Future<void> saveUserChoice(
    int userId,
    DisplayModule module,
    DisplayMode? mode,
  );

  /// Retient (ou oublie) la présentation par défaut d'un rôle.
  Future<void> saveRoleDefault(
    UserRole role,
    DisplayModule module,
    DisplayMode? mode,
  );
}

/// Retient les présentations avec shared_preferences, sur l'appareil.
///
/// Les clés :
/// - `affichage.compte.<numéro du compte>.<liste>` : le choix d'une
///   personne. Il est rangé sous son numéro : il reste après une
///   déconnexion, et chacun retrouve le sien sur un appareil partagé ;
/// - `affichage.role.<rôle>.<liste>` : la présentation par défaut d'un rôle.
///
/// La valeur est le nom de la présentation (`grid`, `cards`…).
class SharedPreferencesDisplayStore implements DisplayPreferencesStore {
  SharedPreferencesDisplayStore([SharedPreferencesAsync? preferences])
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _prefix = 'affichage.';

  final SharedPreferencesAsync _preferences;

  static String userKey(int userId, DisplayModule module) =>
      '${_prefix}compte.$userId.${module.key}';

  static String roleKey(UserRole role, DisplayModule module) =>
      '${_prefix}role.${role.apiValue}.${module.key}';

  @override
  Future<DisplayPreferences> load() async {
    try {
      final keys = {
        for (final key in await _preferences.getKeys())
          if (key.startsWith(_prefix)) key,
      };
      if (keys.isEmpty) {
        return const DisplayPreferences();
      }
      return parse(await _preferences.getAll(allowList: keys));
    } on Exception {
      // Lecture impossible : les présentations d'origine s'appliquent.
      return const DisplayPreferences();
    }
  }

  /// Relit les valeurs enregistrées. Une valeur illisible (présentation
  /// retirée d'une liste, rôle inconnu…) est simplement ignorée.
  static DisplayPreferences parse(Map<String, Object?> values) {
    final byUser = <(int, DisplayModule), DisplayMode>{};
    final byRole = <(UserRole, DisplayModule), DisplayMode>{};
    for (final MapEntry(:key, :value) in values.entries) {
      final parts = key.split('.');
      if (parts.length != 4 || '${parts[0]}.' != _prefix || value is! String) {
        continue;
      }
      final module = DisplayModule.fromKey(parts[3]);
      final mode = DisplayMode.fromName(value);
      if (module == null || mode == null || !module.modes.contains(mode)) {
        continue;
      }
      switch (parts[1]) {
        case 'compte':
          if (int.tryParse(parts[2]) case final userId?) {
            byUser[(userId, module)] = mode;
          }
        case 'role':
          if (UserRole.fromApi(parts[2]) case final role?) {
            byRole[(role, module)] = mode;
          }
      }
    }
    return DisplayPreferences(byUser: byUser, byRole: byRole);
  }

  @override
  Future<void> saveUserChoice(
    int userId,
    DisplayModule module,
    DisplayMode? mode,
  ) => _save(userKey(userId, module), mode);

  @override
  Future<void> saveRoleDefault(
    UserRole role,
    DisplayModule module,
    DisplayMode? mode,
  ) => _save(roleKey(role, module), mode);

  Future<void> _save(String key, DisplayMode? mode) async {
    try {
      if (mode == null) {
        await _preferences.remove(key);
      } else {
        await _preferences.setString(key, mode.name);
      }
    } on Exception {
      // Pas grave : le choix vaut pour cette fois, il ne sera pas retenu.
    }
  }
}
