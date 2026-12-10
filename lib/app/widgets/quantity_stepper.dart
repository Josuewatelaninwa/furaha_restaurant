import 'package:material_ui/material_ui.dart';

/// Les boutons − et + autour d'une quantité : plats de la prise de
/// commande, nombre de personnes d'une réservation.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.label,
    required this.quantity,
    required this.onIncrement,
    required this.onDecrement,
  });

  /// Ce que l'on compte (« Poulet braisé », « une personne ») : lu par le
  /// lecteur d'écran sur chaque bouton (« Retirer … », « Ajouter … »).
  final String label;
  final int quantity;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Retirer $label',
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: onDecrement,
        ),
        SizedBox(
          width: 28,
          child: Text(
            '$quantity',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          tooltip: 'Ajouter $label',
          icon: const Icon(Icons.add_circle_outline),
          onPressed: onIncrement,
        ),
      ],
    );
  }
}
