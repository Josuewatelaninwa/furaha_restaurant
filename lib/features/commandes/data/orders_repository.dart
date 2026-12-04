import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/network/api_request.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';

/// Les filtres d'une liste de commandes (paramètres de GET /orders).
///
/// Il sert aussi de « clé » pour Riverpod : deux filtres identiques donnent
/// la même liste, d'où `==` et `hashCode` ci-dessous.
class OrdersQuery {
  const OrdersQuery({
    this.statuses = const [],
    this.type,
    this.tableId,
    this.date,
    this.perPage = 20,
  });

  /// Nombre de commandes par page (100 au plus, limite de l'API).
  final int perPage;

  final List<OrderStatus> statuses;
  final OrderType? type;
  final int? tableId;

  /// Jour au format AAAA-MM-JJ.
  final String? date;

  Map<String, Object> toQueryParameters() => {
    if (statuses.isNotEmpty)
      'statut': statuses.map((status) => status.apiValue).join(','),
    if (type != null) 'type': type!.apiValue,
    // `?valeur` : l'entrée n'est ajoutée que si la valeur n'est pas nulle.
    'restaurant_table_id': ?tableId,
    'date': ?date,
  };

  String get _key => '${toQueryParameters()} $perPage';

  @override
  bool operator ==(Object other) => other is OrdersQuery && other._key == _key;

  @override
  int get hashCode => _key.hashCode;
}

/// Les appels à l'API pour les commandes.
class OrdersRepository {
  OrdersRepository(this._dio);

  final Dio _dio;

  /// GET /orders (paginé). Un serveur ne reçoit que ses commandes et celles
  /// à valider ; la cuisine, la caisse et l'admin les reçoivent toutes.
  Future<Paginated<Order>> list(
    OrdersQuery query, {
    int page = 1,
    int perPage = 20,
  }) async {
    final json = await requestJson(
      () => _dio.get<Object?>(
        '/orders',
        queryParameters: {
          ...query.toQueryParameters(),
          'page': page,
          'per_page': perPage,
        },
      ),
    );
    return parseApi(() => Paginated.fromJson(json, Order.fromJson));
  }

  /// GET /orders/{id}.
  Future<Order> get(int id) => _single(() => _dio.get<Object?>('/orders/$id'));

  /// POST /orders : sur place avec [tableId], ou à emporter avec [nomClient].
  Future<Order> create({
    required OrderType type,
    required List<Map<String, Object>> items,
    int? tableId,
    String? nomClient,
  }) => _single(
    () => _dio.post<Object?>(
      '/orders',
      data: {
        'type': type.apiValue,
        if (type == OrderType.surPlace) 'restaurant_table_id': tableId,
        if (type == OrderType.emporter) 'nom_client': nomClient,
        'items': items,
      },
    ),
  );

  /// PUT /orders/{id} : remplace les plats (commande encore en attente).
  Future<Order> updateItems(int id, List<Map<String, Object>> items) =>
      _single(() => _dio.put<Object?>('/orders/$id', data: {'items': items}));

  /// PATCH /orders/{id}/status.
  Future<Order> changeStatus(int id, OrderStatus status) => _single(
    () => _dio.patch<Object?>(
      '/orders/$id/status',
      data: {'statut': status.apiValue},
    ),
  );

  Future<Order> _single(Future<Response<Object?>> Function() request) async {
    final json = await requestJson(request);
    return parseApi(() => Order.fromJson(json.requireMap('data')));
  }
}

final ordersRepositoryProvider = Provider<OrdersRepository>(
  (ref) => OrdersRepository(ref.watch(dioProvider)),
);
