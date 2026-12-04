import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:material_ui/material_ui.dart';

/// Une boîte de dialogue de formulaire, commune à l'administration (plats,
/// catégories, tables, comptes) : titre, champs, erreur générale, puis les
/// boutons « Supprimer » (facultatif), « Annuler » et le bouton principal.
///
/// Elle ne fait qu'afficher : chaque formulaire garde ses champs, envoie
/// lui-même sa requête et indique s'il est occupé ([busy]).
class FormDialog extends StatelessWidget {
  const FormDialog({
    super.key,
    required this.title,
    required this.children,
    required this.onSubmit,
    this.submitLabel = 'Enregistrer',
    this.busy = false,
    this.error,
    this.onDelete,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback onSubmit;
  final String submitLabel;

  /// Vrai pendant l'envoi : les boutons sont désactivés.
  final bool busy;

  /// Erreur qui ne concerne aucun champ précis (409, réseau…).
  final String? error;

  /// Affiche « Supprimer » quand il est fourni.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(title),
      // Défile quand le clavier réduit la place disponible.
      scrollable: true,
      content: SizedBox(
        // 440 pixels au plus ; moins sur un petit téléphone.
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...children,
            if (error case final error?) ...[
              const SizedBox(height: 16),
              Text(
                error,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (onDelete case final onDelete?)
          TextButton(
            onPressed: busy ? null : onDelete,
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
            ),
            child: const Text('Supprimer'),
          ),
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: busy ? null : onSubmit,
          child: busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : Text(submitLabel),
        ),
      ],
    );
  }
}

/// Espace vertical entre deux champs d'un formulaire.
const formGap = SizedBox(height: 16);

/// Demande confirmation avant une action définitive. Renvoie vrai si la
/// personne confirme.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Annuler',
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// « Supprimer X ? » : le titre des confirmations de suppression, avec
/// l'espace insécable de la typographie française avant le point
/// d'interrogation.
String deleteQuestion(String what) => 'Supprimer $what$nbsp?';
