import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Écran affiché quand l'app a été lancée sans configuration valable
/// (par exemple sans API_BASE_URL). Il s'adresse au développeur.
class ConfigErrorScreen extends StatelessWidget {
  const ConfigErrorScreen({super.key, required this.problems});

  final List<String> problems;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // Symbole seul (écran d'état) ; la liste étire ses enfants, Align
            // garde au logo sa propre taille.
            const Align(
              alignment: Alignment.centerLeft,
              child: BrandLogo.symbol(size: 48),
            ),
            const SizedBox(height: 12),
            const KickerLabel('Configuration'),
            const SizedBox(height: 8),
            const TwoToneTitle(
              lead: 'L’application',
              highlight: 'n’est pas configurée',
            ),
            const SizedBox(height: 16),
            for (final problem in problems)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '• $problem',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Text(
              'Lancez l’application avec la configuration de développement :',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SelectableText(
                  'flutter run --dart-define-from-file=config/dev.json',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Le fichier config/dev.json se crée à partir de '
              'config/dev.example.json (voir le README).',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
