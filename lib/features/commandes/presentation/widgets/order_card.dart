import 'package:furaha_restaurant/app/widgets/status_pill.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';
import 'package:material_ui/material_ui.dart';

/// Le résumé d'une commande dans une liste.
class OrderCard extends StatelessWidget {
  const OrderCard({
    super.key,
    required this.order,
    required this.now,
    this.onTap,
  });

  final Order order;

  /// L'heure actuelle, pour écrire « aujourd’hui 14:05 ».
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final count = order.itemCount;
    final createdAt = order.createdAt;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      order.title,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 8),
                  OrderStatusPill(order.statut),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'N°$nbsp${order.id} · $count ${count > 1 ? 'articles' : 'article'}'
                ' · ${formatMoney(order.total)}',
                style: secondary,
              ),
              if (createdAt != null || order.fromQrCode) ...[
                const SizedBox(height: 4),
                Wrap(
                  spacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (createdAt != null)
                      Text(
                        formatDateTime(createdAt, now: now),
                        style: secondary,
                      ),
                    if (order.fromQrCode)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.qr_code_2,
                            size: 16,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text('Par QR code', style: secondary),
                        ],
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Une commande en liste : une ligne compacte, avec les mêmes informations
/// que la carte.
class OrderListTile extends StatelessWidget {
  const OrderListTile({
    super.key,
    required this.order,
    required this.now,
    this.onTap,
  });

  final Order order;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final count = order.itemCount;
    final createdAt = order.createdAt;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        order.fromQrCode
            ? Icons.qr_code_2
            : order.type == OrderType.emporter
            ? Icons.takeout_dining_outlined
            : Icons.table_restaurant_outlined,
        semanticLabel: order.fromQrCode ? 'Par QR code' : null,
      ),
      title: Text(order.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          'N°$nbsp${order.id}',
          '$count ${count > 1 ? 'articles' : 'article'}',
          formatMoney(order.total),
          if (createdAt != null) formatDateTime(createdAt, now: now),
        ].join(' · '),
      ),
      trailing: OrderStatusPill(order.statut),
      onTap: onTap,
    );
  }
}
