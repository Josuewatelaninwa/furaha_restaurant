import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/widgets/account_button.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/app/widgets/status_pill.dart';
import 'package:furaha_restaurant/core/clock.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/commandes/application/orders_controllers.dart';
import 'package:furaha_restaurant/features/commandes/data/orders_repository.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// La file de la cuisine : les commandes à préparer (en attente) et celles
/// en cours (en préparation), de la plus ancienne à la plus récente.
///
/// Le temps réel l'actualise dès qu'une commande arrive ou change.
class KitchenQueueScreen extends ConsumerStatefulWidget {
  const KitchenQueueScreen({super.key});

  /// Les commandes de la file (100 au plus, la limite de l'API).
  static const query = OrdersQuery(
    statuses: [OrderStatus.enAttente, OrderStatus.enPreparation],
    perPage: 100,
  );

  /// Au-delà, le temps d'attente s'affiche en rouge.
  static const lateAfter = Duration(minutes: 20);

  @override
  ConsumerState<KitchenQueueScreen> createState() => _KitchenQueueScreenState();
}

class _KitchenQueueScreenState extends ConsumerState<KitchenQueueScreen> {
  /// Commandes dont le changement de statut est en cours d'envoi.
  final _busy = <int>{};

  @override
  Widget build(BuildContext context) {
    final provider = ordersListProvider(KitchenQueueScreen.query);
    final queue = ref.watch(provider);
    final now =
        ref.watch(tickingNowProvider).value ?? ref.watch(clockProvider)();

    return Scaffold(
      appBar: AppBar(
        title: const Text('File de la cuisine'),
        actions: const [AccountButton()],
      ),
      body: AsyncValueView(
        value: queue,
        onRetry: () => ref.invalidate(provider),
        data: (page) {
          final waiting = [
            for (final order in page.orders)
              if (order.statut == OrderStatus.enAttente) order,
          ];
          final cooking = [
            for (final order in page.orders)
              if (order.statut == OrderStatus.enPreparation) order,
          ];
          Widget column(String title, List<Order> orders, String empty) =>
              _QueueSection(
                title: '$title (${orders.length})',
                emptyMessage: empty,
                children: [
                  for (final order in orders)
                    KitchenTicket(
                      order: order,
                      now: now,
                      busy: _busy.contains(order.id),
                      onAdvance: () => _advance(order),
                      onOpen: () => context.push(
                        AppRoutes.order(UserRole.cuisinier, order.id),
                      ),
                    ),
                ],
              );
          final waitingColumn = column(
            'À préparer',
            waiting,
            'Aucune commande en attente.',
          );
          final cookingColumn = column(
            'En préparation',
            cooking,
            'Rien en préparation.',
          );
          return RefreshIndicator(
            onRefresh: () => runWithMessage(
              context,
              () => ref.read(provider.notifier).refresh(),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Tablette ou écran large : deux colonnes côte à côte.
                if (constraints.maxWidth >= 840) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _scroll([waitingColumn])),
                      Expanded(child: _scroll([cookingColumn])),
                    ],
                  );
                }
                // Téléphone : les deux sections l'une sous l'autre.
                return _scroll([waitingColumn, cookingColumn]);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _scroll(List<Widget> children) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
    children: children,
  );

  /// En attente → en préparation → prête.
  Future<void> _advance(Order order) async {
    final next = order.statut.nextFor(UserRole.cuisinier);
    if (next.isEmpty) {
      return;
    }
    setState(() => _busy.add(order.id));
    try {
      await ref
          .read(ordersRepositoryProvider)
          .changeStatus(order.id, next.first);
      if (mounted && next.first == OrderStatus.prete) {
        showMessage(context, '${order.title} : commande prête.');
      }
    } on ApiException catch (error) {
      if (mounted) {
        showMessage(context, error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy.remove(order.id));
        ref.invalidate(ordersListProvider);
      }
    }
  }
}

class _QueueSection extends StatelessWidget {
  const _QueueSection({
    required this.title,
    required this.emptyMessage,
    required this.children,
  });

  final String title;
  final String emptyMessage;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
          child: Text(title, style: theme.textTheme.titleLarge),
        ),
        if (children.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              emptyMessage,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final child in children) ...[child, const SizedBox(height: 12)],
      ],
    );
  }
}

/// Un « bon » de cuisine : la table, l'attente, les plats avec leurs notes,
/// et le bouton de l'étape suivante.
class KitchenTicket extends StatelessWidget {
  const KitchenTicket({
    super.key,
    required this.order,
    required this.now,
    required this.onAdvance,
    this.onOpen,
    this.busy = false,
  });

  final Order order;
  final DateTime now;
  final VoidCallback onAdvance;
  final VoidCallback? onOpen;
  final bool busy;

  /// Depuis quand la commande attend l'étape suivante.
  DateTime? get _since => order.statut == OrderStatus.enPreparation
      ? order.preparationStartedAt ?? order.createdAt
      : order.validatedAt ?? order.createdAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final since = _since;
    final late =
        since != null && now.difference(since) >= KitchenQueueScreen.lateAfter;
    final next = order.statut.nextFor(UserRole.cuisinier);
    final serveur = order.serveurNom;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(order.title, style: theme.textTheme.titleLarge),
                  ),
                  if (since != null)
                    Text(
                      formatElapsed(since, now: now),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: late
                            ? theme.colorScheme.error
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      ['N°$nbsp${order.id}', ?serveur].join(' · '),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  OrderStatusPill(order.statut),
                ],
              ),
              const Divider(height: 24),
              for (final line in order.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 44,
                        child: Text(
                          '${line.quantite}$nbsp×',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              line.displayName,
                              style: theme.textTheme.titleMedium,
                            ),
                            // La note du serveur, bien visible pour la cuisine.
                            if (line.note case final note? when note.isNotEmpty)
                              Text(
                                note,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (next.isNotEmpty) ...[
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: busy ? null : onAdvance,
                  child: Text(order.statut.actionLabel(next.first)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
