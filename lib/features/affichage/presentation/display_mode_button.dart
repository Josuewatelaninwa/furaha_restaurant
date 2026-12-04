import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:material_ui/material_ui.dart';

/// L'icône de chaque présentation.
extension DisplayModeIcon on DisplayMode {
  IconData get icon => switch (this) {
    DisplayMode.list => Icons.view_list_outlined,
    DisplayMode.cards => Icons.view_agenda_outlined,
    DisplayMode.grid => Icons.grid_view_outlined,
    DisplayMode.table => Icons.table_rows_outlined,
    DisplayMode.plan => Icons.map_outlined,
    DisplayMode.kanban => Icons.view_kanban_outlined,
    DisplayMode.timeline => Icons.timeline,
  };
}

/// Le sélecteur de présentation : un bouton discret qui montre l'icône de
/// la présentation actuelle, et ouvre la liste des présentations adaptées
/// à [module]. Le choix est retenu pour la personne connectée.
class DisplayModeButton extends ConsumerWidget {
  const DisplayModeButton({super.key, required this.module});

  final DisplayModule module;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final current = ref.watch(displayModeProvider(module));
    return PopupMenuButton<DisplayMode>(
      tooltip: 'Présentation ${module.ofWhat}',
      icon: Icon(current.icon),
      initialValue: current,
      onSelected: (mode) =>
          ref.read(displayPreferencesProvider.notifier).choose(module, mode),
      itemBuilder: (context) => [
        for (final mode in module.modes)
          PopupMenuItem(
            value: mode,
            child: Row(
              children: [
                Icon(
                  mode.icon,
                  color: mode == current ? theme.colorScheme.primary : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(mode.label, style: theme.textTheme.titleSmall),
                      Text(
                        mode.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (mode == current) ...[
                  const SizedBox(width: 12),
                  Icon(
                    Icons.check,
                    color: theme.colorScheme.primary,
                    semanticLabel: 'présentation actuelle',
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
