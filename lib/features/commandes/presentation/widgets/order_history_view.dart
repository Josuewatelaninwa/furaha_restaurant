import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/presentation/layouts.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';
import 'package:material_ui/material_ui.dart';

/// Une étape franchie par une commande, avec son heure.
typedef OrderHistoryStep = ({String label, DateTime date});

/// Les étapes déjà franchies par [order], dans l'ordre, d'après les dates
/// fournies par l'API. « Payée » prend l'heure du dernier paiement.
List<OrderHistoryStep> historyOf(Order order) {
  final lastPayment = order.payments.isEmpty
      ? null
      : order.payments.last.paidAt;
  return [
    if (order.createdAt case final date?) (label: 'Créée', date: date),
    if (order.validatedAt case final date? when order.fromQrCode)
      (label: 'Validée', date: date),
    if (order.preparationStartedAt case final date?)
      (label: 'En préparation', date: date),
    if (order.readyAt case final date?) (label: 'Prête', date: date),
    if (order.servedAt case final date?) (label: 'Servie', date: date),
    if (lastPayment != null && order.statut == OrderStatus.payee)
      (label: 'Payée', date: lastPayment),
  ];
}

/// Le temps passé entre deux étapes : « moins d’une minute », « 12 min »,
/// « 1 h 05 ».
String stepDuration(DateTime from, DateTime to) =>
    to.difference(from).inMinutes < 1
    ? 'moins d’une minute'
    : formatElapsed(from, now: to);

/// L'historique d'une commande dans la présentation [mode] : une
/// chronologie (d'origine), ou un tableau avec la durée de chaque étape.
///
/// Ce n'est pas une liste qui défile : elle se place dans une page.
class OrderHistoryView extends StatelessWidget {
  const OrderHistoryView({
    super.key,
    required this.steps,
    required this.mode,
    required this.now,
  });

  final List<OrderHistoryStep> steps;
  final DisplayMode mode;
  final DateTime now;

  @override
  Widget build(BuildContext context) =>
      mode == DisplayMode.table ? _table() : _timeline(context);

  Widget _table() {
    return WideTable(
      table: DataTable(
        columns: const [
          DataColumn(label: Text('Étape')),
          DataColumn(label: Text('Heure')),
          DataColumn(label: Text('Après l’étape précédente')),
        ],
        rows: [
          for (final (index, step) in steps.indexed)
            DataRow(
              cells: [
                DataCell(Text(step.label)),
                DataCell(Text(formatDateTime(step.date, now: now))),
                DataCell(
                  Text(
                    index == 0
                        ? '—'
                        : stepDuration(steps[index - 1].date, step.date),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Une ligne verticale reliant des points : un par étape.
  Widget _timeline(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, step) in steps.indexed)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Le point de l'étape et le trait qui mène à la suivante.
              SizedBox(
                width: 24,
                child: Column(
                  children: [
                    const SizedBox(height: 4),
                    Icon(
                      index == steps.length - 1
                          ? Icons.radio_button_checked
                          : Icons.check_circle,
                      size: 16,
                      color: scheme.primary,
                    ),
                    if (index < steps.length - 1)
                      Container(
                        width: 2,
                        height: 30,
                        margin: const EdgeInsets.only(top: 2),
                        color: scheme.outlineVariant,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(step.label, style: theme.textTheme.titleSmall),
                      Text(
                        [
                          formatDateTime(step.date, now: now),
                          if (index > 0)
                            'après '
                                '${stepDuration(steps[index - 1].date, step.date)}',
                        ].join(' · '),
                        style: secondary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
