import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/widgets/account_button.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/core/clock.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/presentation/display_mode_button.dart';
import 'package:furaha_restaurant/features/affichage/presentation/layouts.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/commandes/application/orders_controllers.dart';
import 'package:furaha_restaurant/features/commandes/data/orders_repository.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';
import 'package:furaha_restaurant/features/commandes/presentation/widgets/order_card.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Les filtres proposés en haut de la liste des commandes.
enum OrdersFilter {
  enCours('En cours', [
    OrderStatus.aValider,
    OrderStatus.enAttente,
    OrderStatus.enPreparation,
    OrderStatus.prete,
  ]),
  aValider('À valider', [OrderStatus.aValider]),
  servies('Servies', [OrderStatus.servie]),
  payees('Payées', [OrderStatus.payee]),
  annulees('Annulées', [OrderStatus.annulee]),
  aEncaisser('À encaisser', [OrderStatus.servie]),
  toutes('Toutes', []);

  const OrdersFilter(this.label, this.statuses);

  /// Filtres de l'espace Service en salle.
  static const forService = [
    enCours,
    aValider,
    servies,
    payees,
    annulees,
    toutes,
  ];

  /// Filtres de l'espace Caisse.
  static const forCaisse = [aEncaisser, payees, toutes];

  final String label;
  final List<OrderStatus> statuses;

  OrdersQuery get query => OrdersQuery(statuses: statuses);
}

/// La liste des commandes, en cartes (présentation d'origine), en liste
/// compacte ou en kanban (une colonne par statut). Pour un serveur, l'API
/// ne renvoie que ses propres commandes et celles passées par QR code.
class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({
    super.key,
    this.title = 'Mes commandes',
    this.filters = OrdersFilter.forService,
  });

  final String title;

  /// Les filtres proposés ; le premier est choisi à l'ouverture.
  final List<OrdersFilter> filters;

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  late var _filter = widget.filters.first;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final provider = ordersListProvider(_filter.query);
    final orders = ref.watch(provider);
    final now =
        ref.watch(tickingNowProvider).value ?? ref.watch(clockProvider)();
    final mode = ref.watch(displayModeProvider(DisplayModule.orders));

    VoidCallback? openOf(Order order) => user == null
        ? null
        : () => context.push(AppRoutes.order(user.role, order.id));

    Widget more(OrdersPage page) => Center(
      child: page.isLoadingMore
          ? const Padding(
              padding: EdgeInsets.all(8),
              child: CircularProgressIndicator(),
            )
          : TextButton(
              onPressed: () => runWithMessage(
                context,
                () => ref.read(provider.notifier).loadMore(),
              ),
              child: const Text('Afficher plus'),
            ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: const [
          DisplayModeButton(module: DisplayModule.orders),
          AccountButton(),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                for (final filter in widget.filters)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(filter.label),
                      selected: filter == _filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      body: AsyncValueView(
        value: orders,
        onRetry: () => ref.invalidate(provider),
        data: (page) => RefreshIndicator(
          onRefresh: () => runWithMessage(
            context,
            () => ref.read(provider.notifier).refresh(),
          ),
          // Tirer vers le bas actualise aussi depuis une colonne du kanban.
          notificationPredicate: (notification) =>
              notification.metrics.axis == Axis.vertical,
          child: page.orders.isEmpty
              ? const EmptyListView(
                  icon: Icons.receipt_long_outlined,
                  message: 'Aucune commande dans cette liste.',
                )
              : switch (mode) {
                  DisplayMode.kanban => Column(
                    children: [
                      Expanded(
                        child: KanbanBoard(
                          columns: [
                            // « Toutes » : une colonne pour chaque statut.
                            for (final status
                                in _filter.statuses.isEmpty
                                    ? OrderStatus.values
                                    : _filter.statuses)
                              KanbanColumnData(
                                title: status.label,
                                emptyMessage: 'Aucune commande.',
                                children: [
                                  for (final order in page.orders)
                                    if (order.statut == status)
                                      OrderCard(
                                        order: order,
                                        now: now,
                                        onTap: openOf(order),
                                      ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      if (page.hasMore) more(page),
                    ],
                  ),
                  DisplayMode.list => ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: page.orders.length + (page.hasMore ? 1 : 0),
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      if (index == page.orders.length) {
                        return more(page);
                      }
                      final order = page.orders[index];
                      return OrderListTile(
                        order: order,
                        now: now,
                        onTap: openOf(order),
                      );
                    },
                  ),
                  _ => ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: page.orders.length + (page.hasMore ? 1 : 0),
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      if (index == page.orders.length) {
                        return more(page);
                      }
                      final order = page.orders[index];
                      return OrderCard(
                        order: order,
                        now: now,
                        onTap: openOf(order),
                      );
                    },
                  ),
                },
        ),
      ),
    );
  }
}
