import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/theme/theme_mode_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Choix du thème : Système (suit le téléphone), Clair ou Sombre.
///
/// Un `ConsumerWidget` est un widget qui peut lire les providers de Riverpod
/// grâce au paramètre `ref`.
class ThemeModeSelector extends ConsumerWidget {
  const ThemeModeSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeControllerProvider);
    return SegmentedButton<ThemeMode>(
      segments: const [
        ButtonSegment(value: ThemeMode.system, label: Text('Système')),
        ButtonSegment(value: ThemeMode.light, label: Text('Clair')),
        ButtonSegment(value: ThemeMode.dark, label: Text('Sombre')),
      ],
      selected: {mode},
      // Pas de coche : la couleur orange suffit à montrer le choix, et les
      // trois libellés tiennent ainsi sur les petits écrans.
      showSelectedIcon: false,
      onSelectionChanged: (selection) => ref
          .read(themeModeControllerProvider.notifier)
          .select(selection.single),
    );
  }
}
