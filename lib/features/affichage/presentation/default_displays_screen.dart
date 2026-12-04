import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/presentation/display_mode_button.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:material_ui/material_ui.dart';

/// Les présentations par défaut, réglées par l'administration : pour
/// chaque espace, la présentation proposée à ceux qui n'ont pas encore
/// choisi la leur. Le choix de chacun l'emporte toujours.
///
/// L'API ne sait pas encore garder ces réglages (DEMANDE AU BACKEND
/// n° 5) : ils sont enregistrés sur cet appareil.
class DefaultDisplaysScreen extends ConsumerWidget {
  const DefaultDisplaysScreen({super.key});

  /// L'ordre des espaces à l'écran.
  static const _roles = [
    UserRole.serveur,
    UserRole.cuisinier,
    UserRole.caissier,
    UserRole.admin,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final preferences = ref.watch(displayPreferencesProvider);
    final controller = ref.read(displayPreferencesProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Présentations par défaut')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            'La présentation proposée dans chaque espace, pour les personnes '
            'qui n’ont pas encore choisi la leur. Le choix de chacun '
            'l’emporte toujours. Ces réglages sont enregistrés sur cet '
            'appareil.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          for (final role in _roles) ...[
            const SizedBox(height: 24),
            KickerLabel('Espace ${role.spaceLabel}'),
            for (final module in DisplayModule.forRole(role)) ...[
              const SizedBox(height: 12),
              Text(module.label, style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              // Défile de gauche à droite si le texte du téléphone est très
              // grand, au lieu de déborder.
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SegmentedButton<DisplayMode>(
                  segments: [
                    for (final mode in module.modes)
                      ButtonSegment(
                        value: mode,
                        icon: Icon(mode.icon),
                        label: Text(mode.label),
                      ),
                  ],
                  selected: {preferences.roleDefault(role, module)},
                  showSelectedIcon: false,
                  onSelectionChanged: (selection) =>
                      controller.setRoleDefault(role, module, selection.single),
                ),
              ),
            ],
          ],
          const SizedBox(height: 32),
          OutlinedButton.icon(
            onPressed: preferences.byRole.isEmpty
                ? null
                : controller.resetRoleDefaults,
            icon: const Icon(Icons.restart_alt),
            label: const Text('Rétablir les présentations d’origine'),
          ),
        ],
      ),
    );
  }
}
