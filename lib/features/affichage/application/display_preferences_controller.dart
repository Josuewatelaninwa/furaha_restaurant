import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/features/affichage/data/display_preferences_store.dart';
import 'package:furaha_restaurant/features/affichage/domain/display_mode.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';

export 'package:furaha_restaurant/features/affichage/domain/display_mode.dart';

final displayPreferencesStoreProvider = Provider<DisplayPreferencesStore>(
  (ref) => SharedPreferencesDisplayStore(),
);

/// Les présentations lues au lancement (dans main.dart), avant le premier
/// affichage : chaque liste s'ouvre directement dans la bonne présentation.
final initialDisplayPreferencesProvider = Provider<DisplayPreferences>(
  (ref) => const DisplayPreferences(),
);

/// Les présentations choisies sur cet appareil : celles de chaque personne
/// et celles que l'administration propose à chaque rôle.
class DisplayPreferencesController extends Notifier<DisplayPreferences> {
  @override
  DisplayPreferences build() => ref.watch(initialDisplayPreferencesProvider);

  DisplayPreferencesStore get _store =>
      ref.read(displayPreferencesStoreProvider);

  /// La personne connectée choisit la présentation de [module].
  Future<void> choose(DisplayModule module, DisplayMode mode) async {
    final user = ref.read(currentUserProvider);
    // Seules les présentations prévues pour cette liste sont acceptées.
    if (user == null || !module.modes.contains(mode)) {
      return;
    }
    state = state.withUserChoice(user.id, module, mode);
    await _store.saveUserChoice(user.id, module, mode);
  }

  /// Oublie les choix de la personne connectée : elle retrouve les
  /// présentations par défaut de son rôle.
  Future<void> resetMine() async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      return;
    }
    for (final module in DisplayModule.values) {
      if (state.byUser.containsKey((user.id, module))) {
        state = state.withUserChoice(user.id, module, null);
        await _store.saveUserChoice(user.id, module, null);
      }
    }
  }

  /// L'administration fixe la présentation proposée à [role] pour
  /// [module]. Choisir celle d'origine efface simplement le réglage.
  Future<void> setRoleDefault(
    UserRole role,
    DisplayModule module,
    DisplayMode mode,
  ) async {
    if (!_isAdmin || !module.modes.contains(mode)) {
      return;
    }
    final saved = mode == module.originalFor(role) ? null : mode;
    state = state.withRoleDefault(role, module, saved);
    await _store.saveRoleDefault(role, module, saved);
  }

  /// L'administration revient aux présentations d'origine pour tous les
  /// rôles (les choix personnels ne changent pas).
  Future<void> resetRoleDefaults() async {
    if (!_isAdmin) {
      return;
    }
    for (final (role, module) in state.byRole.keys.toList()) {
      state = state.withRoleDefault(role, module, null);
      await _store.saveRoleDefault(role, module, null);
    }
  }

  bool get _isAdmin => ref.read(currentUserProvider)?.role == UserRole.admin;
}

final displayPreferencesProvider =
    NotifierProvider<DisplayPreferencesController, DisplayPreferences>(
      DisplayPreferencesController.new,
    );

/// La présentation de [module] pour la personne connectée.
final displayModeProvider = Provider.family<DisplayMode, DisplayModule>((
  ref,
  module,
) {
  final user = ref.watch(currentUserProvider);
  if (user == null) {
    return module.modes.last;
  }
  return ref.watch(displayPreferencesProvider).resolve(user, module);
});
