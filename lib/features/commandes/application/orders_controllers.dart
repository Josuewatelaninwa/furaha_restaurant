import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/core/network/api_request.dart';
import 'package:furaha_restaurant/features/commandes/data/orders_repository.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';

/// Une liste de commandes déjà chargée, page par page.
class OrdersPage {
  const OrdersPage({
    required this.orders,
    required this.currentPage,
    required this.lastPage,
    this.isLoadingMore = false,
  });

  factory OrdersPage.first(Paginated<Order> page) => OrdersPage(
    orders: page.items,
    currentPage: page.currentPage,
    lastPage: page.lastPage,
  );

  final List<Order> orders;
  final int currentPage;
  final int lastPage;
  final bool isLoadingMore;

  bool get hasMore => currentPage < lastPage;

  OrdersPage copyWith({List<Order>? orders, bool? isLoadingMore}) => OrdersPage(
    orders: orders ?? this.orders,
    currentPage: currentPage,
    lastPage: lastPage,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
  );

  /// Ajoute la page suivante, sans doublon (une commande peut avoir changé
  /// de position entre deux chargements).
  OrdersPage append(Paginated<Order> next) {
    final known = {for (final order in orders) order.id};
    return OrdersPage(
      orders: [
        ...orders,
        for (final order in next.items)
          if (!known.contains(order.id)) order,
      ],
      currentPage: next.currentPage,
      lastPage: next.lastPage,
    );
  }
}

/// Une liste de commandes filtrée (une par jeu de filtres : « family »).
///
/// C'est un AsyncNotifier : son état est un `AsyncValue` (chargement,
/// données ou erreur), que l'écran affiche avec un `switch`.
class OrdersListController extends AsyncNotifier<OrdersPage> {
  OrdersListController(this.query);

  final OrdersQuery query;

  OrdersRepository get _repository => ref.read(ordersRepositoryProvider);

  @override
  Future<OrdersPage> build() async => OrdersPage.first(
    await ref
        .watch(ordersRepositoryProvider)
        .list(query, perPage: query.perPage),
  );

  /// « Tirer pour actualiser ». En cas d'échec, la liste affichée reste en
  /// place et l'erreur remonte à l'écran (qui affiche un message).
  Future<void> refresh() async {
    final page = await _repository.list(query, perPage: query.perPage);
    if (ref.mounted) {
      state = AsyncData(OrdersPage.first(page));
    }
  }

  /// Charge la page suivante (en bas de la liste).
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.isLoadingMore) {
      return;
    }
    state = AsyncData(current.copyWith(isLoadingMore: true));
    try {
      final next = await _repository.list(
        query,
        page: current.currentPage + 1,
        perPage: query.perPage,
      );
      if (ref.mounted) {
        state = AsyncData(current.append(next));
      }
    } on ApiException {
      if (ref.mounted) {
        state = AsyncData(current.copyWith(isLoadingMore: false));
      }
      rethrow;
    }
  }
}

final ordersListProvider = AsyncNotifierProvider.autoDispose
    .family<OrdersListController, OrdersPage, OrdersQuery>(
      OrdersListController.new,
    );

/// Le détail d'une commande, avec les actions possibles dessus.
class OrderDetailController extends AsyncNotifier<Order> {
  OrderDetailController(this.orderId);

  final int orderId;

  @override
  Future<Order> build() => ref.watch(ordersRepositoryProvider).get(orderId);

  /// Remplace la commande affichée (après une modification, ou un message
  /// reçu en temps réel).
  void replace(Order order) => state = AsyncData(order);

  /// Change le statut, puis rafraîchit les listes de commandes.
  Future<void> changeStatus(OrderStatus next) async {
    final updated = await ref
        .read(ordersRepositoryProvider)
        .changeStatus(orderId, next);
    if (ref.mounted) {
      state = AsyncData(updated);
      ref.invalidate(ordersListProvider);
    }
  }
}

final orderDetailProvider = AsyncNotifierProvider.autoDispose
    .family<OrderDetailController, Order, int>(OrderDetailController.new);

/// Nombre de commandes passées par QR code qui attendent d'être validées,
/// pour la pastille de l'onglet « Commandes ».
final pendingQrOrdersCountProvider = FutureProvider.autoDispose<int>(
  (ref) async =>
      (await ref
              .watch(ordersRepositoryProvider)
              .list(
                const OrdersQuery(statuses: [OrderStatus.aValider]),
                perPage: 1,
              ))
          .total,
);

/// Nombre de commandes servies, donc à encaisser (pastille de la caisse).
final servedOrdersCountProvider = FutureProvider.autoDispose<int>(
  (ref) async =>
      (await ref
              .watch(ordersRepositoryProvider)
              .list(
                const OrdersQuery(statuses: [OrderStatus.servie]),
                perPage: 1,
              ))
          .total,
);
