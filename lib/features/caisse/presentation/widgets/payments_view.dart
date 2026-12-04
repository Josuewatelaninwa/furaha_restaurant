import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/presentation/layouts.dart';
import 'package:furaha_restaurant/features/caisse/domain/payment.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';
import 'package:material_ui/material_ui.dart';

/// L'icône d'un mode de paiement reçu de l'API.
IconData paymentModeIcon(String apiValue) => switch (apiValue) {
  'especes' => Icons.payments_outlined,
  'carte' => Icons.credit_card,
  'mobile_money' => Icons.phone_android,
  _ => Icons.account_balance_wallet_outlined,
};

/// Des paiements dans la présentation [mode] : liste (d'origine), cartes ou
/// tableau. Les mêmes informations partout : mode, montant, heure, caissier
/// et, en espèces, la monnaie rendue quand l'API la donne.
///
/// Avec [onOpenOrder], chaque paiement indique sa commande et l'ouvre
/// (journal de caisse). Sans, il appartient à la commande affichée.
///
/// Ce n'est pas une liste qui défile : elle se place dans une page.
class PaymentsView extends StatelessWidget {
  const PaymentsView({
    super.key,
    required this.payments,
    required this.mode,
    required this.now,
    this.onOpenOrder,
  });

  final List<OrderPayment> payments;
  final DisplayMode mode;
  final DateTime now;
  final ValueChanged<int>? onOpenOrder;

  String _orderOf(OrderPayment payment) => 'Commande n°$nbsp${payment.orderId}';

  String _details(OrderPayment payment) => [
    if (payment.paidAt case final date?) formatDateTime(date, now: now),
    ?payment.caissierNom,
    if (payment.rendu case final rendu? when rendu > 0)
      'rendu ${formatMoney(rendu)}',
  ].join(' · ');

  VoidCallback? _openOf(OrderPayment payment) {
    final open = onOpenOrder;
    final orderId = payment.orderId;
    return open == null || orderId == null ? null : () => open(orderId);
  }

  @override
  Widget build(BuildContext context) {
    return switch (mode) {
      DisplayMode.table => _table(context),
      DisplayMode.cards => _cards(context),
      _ => _list(context),
    };
  }

  Widget _list(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final showOrder = onOpenOrder != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final payment in payments)
          InkWell(
            onTap: _openOf(payment),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          showOrder
                              ? '${_orderOf(payment)} · '
                                    '${PaymentMode.labelOf(payment.mode)}'
                              : PaymentMode.labelOf(payment.mode),
                        ),
                        Text(_details(payment), style: secondary),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(formatMoney(payment.montant)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _cards(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return MasonryColumns(
      minColumnWidth: 260,
      children: [
        for (final payment in payments)
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _openOf(payment),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      paymentModeIcon(payment.mode),
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            formatMoney(payment.montant),
                            style: theme.textTheme.titleLarge,
                          ),
                          Text(
                            PaymentMode.labelOf(payment.mode),
                            style: theme.textTheme.titleSmall,
                          ),
                          if (onOpenOrder != null)
                            Text(_orderOf(payment), style: secondary),
                          Text(_details(payment), style: secondary),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _table(BuildContext context) {
    final showOrder = onOpenOrder != null;
    return WideTable(
      table: DataTable(
        showCheckboxColumn: false,
        columns: [
          if (showOrder) const DataColumn(label: Text('Commande')),
          const DataColumn(label: Text('Mode')),
          const DataColumn(label: Text('Montant'), numeric: true),
          const DataColumn(label: Text('Heure')),
          const DataColumn(label: Text('Caissier')),
          const DataColumn(label: Text('Rendu'), numeric: true),
        ],
        rows: [
          for (final payment in payments)
            DataRow(
              onSelectChanged: switch (_openOf(payment)) {
                final open? => (_) => open(),
                null => null,
              },
              cells: [
                if (showOrder)
                  DataCell(Text('n°$nbsp${payment.orderId ?? '—'}')),
                DataCell(Text(PaymentMode.labelOf(payment.mode))),
                DataCell(Text(formatMoney(payment.montant))),
                DataCell(
                  Text(switch (payment.paidAt) {
                    final date? => formatDateTime(date, now: now),
                    null => '—',
                  }),
                ),
                DataCell(Text(payment.caissierNom ?? '—')),
                DataCell(
                  Text(switch (payment.rendu) {
                    final rendu? when rendu > 0 => formatMoney(rendu),
                    _ => '—',
                  }),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
