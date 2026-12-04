import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/commandes/data/orders_repository.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';
import 'package:furaha_restaurant/features/menu/data/menu_repository.dart';
import 'package:furaha_restaurant/features/tables/data/tables_repository.dart';

import '../../helpers/fakes.dart';

// Vérifie que l'app envoie à l'API exactement ce que le backend attend
// (chemins, paramètres, corps des requêtes) et lit bien ses réponses.
void main() {
  late FakeServer server;
  late ProviderContainer container;

  setUp(() {
    server = FakeServer();
    container = ProviderContainer.test(
      overrides: testOverrides(server: server, storage: FakeTokenStorage()),
    );
  });

  group('OrdersQuery', () {
    test('paramètres de GET /orders', () {
      const query = OrdersQuery(
        statuses: [OrderStatus.enAttente, OrderStatus.prete],
        type: OrderType.surPlace,
        tableId: 3,
      );
      expect(query.toQueryParameters(), {
        'statut': 'en_attente,prete',
        'type': 'sur_place',
        'restaurant_table_id': 3,
      });
      expect(const OrdersQuery().toQueryParameters(), isEmpty);
    });

    test('deux filtres identiques sont égaux (même liste pour Riverpod)', () {
      expect(
        const OrdersQuery(statuses: [OrderStatus.servie]),
        const OrdersQuery(statuses: [OrderStatus.servie]),
      );
      expect(
        const OrdersQuery(statuses: [OrderStatus.servie]).hashCode,
        const OrdersQuery(statuses: [OrderStatus.servie]).hashCode,
      );
      expect(
        const OrdersQuery(statuses: [OrderStatus.servie]),
        isNot(const OrdersQuery(statuses: [OrderStatus.payee])),
      );
    });
  });

  group('OrdersRepository', () {
    OrdersRepository repository() => container.read(ordersRepositoryProvider);

    test('list : filtres, page et taille de page', () async {
      server.on(
        'GET',
        '/orders',
        FakeResponse(200, pageJson([orderJson()], lastPage: 3)),
      );

      final page = await repository().list(
        const OrdersQuery(statuses: [OrderStatus.prete]),
        page: 2,
      );

      expect(page.items.single.id, 10);
      expect(page.hasMore, isTrue);
      expect(server.requestsTo('GET', '/orders').single.queryParameters, {
        'statut': 'prete',
        'page': 2,
        'per_page': 20,
      });
    });

    test('create sur place : table et plats', () async {
      server.on('POST', '/orders', FakeResponse(201, {'data': orderJson()}));

      await repository().create(
        type: OrderType.surPlace,
        tableId: 4,
        items: [
          {'menu_item_id': 1, 'quantite': 2},
        ],
      );

      expect(server.requestsTo('POST', '/orders').single.data, {
        'type': 'sur_place',
        'restaurant_table_id': 4,
        'items': [
          {'menu_item_id': 1, 'quantite': 2},
        ],
      });
    });

    test('create à emporter : nom du client, sans table', () async {
      server.on('POST', '/orders', FakeResponse(201, {'data': orderJson()}));

      await repository().create(
        type: OrderType.emporter,
        nomClient: 'Mme Kalala',
        items: [
          {'menu_item_id': 1, 'quantite': 1},
        ],
      );

      final body = server.requestsTo('POST', '/orders').single.data as Map;
      expect(body['nom_client'], 'Mme Kalala');
      expect(body.containsKey('restaurant_table_id'), isFalse);
    });

    test('updateItems et changeStatus', () async {
      server.on('PUT', '/orders/5', FakeResponse(200, {'data': orderJson()}));
      server.on(
        'PATCH',
        '/orders/5/status',
        FakeResponse(200, {'data': orderJson(statut: 'servie')}),
      );

      await repository().updateItems(5, [
        {'menu_item_id': 2, 'quantite': 3},
      ]);
      final order = await repository().changeStatus(5, OrderStatus.servie);

      expect(server.requestsTo('PUT', '/orders/5').single.data, {
        'items': [
          {'menu_item_id': 2, 'quantite': 3},
        ],
      });
      expect(server.requestsTo('PATCH', '/orders/5/status').single.data, {
        'statut': 'servie',
      });
      expect(order.statut, OrderStatus.servie);
    });

    test('réponse hors contrat : « réponse inattendue »', () async {
      server.on('GET', '/orders/5', const FakeResponse(200, {'data': 'oups'}));

      await expectLater(
        repository().get(5),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            ApiException.unexpectedResponseMessage,
          ),
        ),
      );
    });

    test('erreur 409 : le message de l’API est gardé tel quel', () async {
      server.on(
        'PUT',
        '/orders/5',
        const FakeResponse(409, {
          'message': 'Seule une commande en attente peut être modifiée.',
        }),
      );

      await expectLater(
        repository().updateItems(5, const []),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            'Seule une commande en attente peut être modifiée.',
          ),
        ),
      );
    });
  });

  group('MenuRepository et TablesRepository', () {
    test('le menu charge toutes les pages de plats', () async {
      server.on(
        'GET',
        '/categories',
        FakeResponse(200, {
          'data': [categoryJson()],
        }),
      );
      server.onRequest('GET', '/menu-items', (request) {
        final page = request.queryParameters['page'] as int;
        return FakeResponse(
          200,
          pageJson(
            [menuItemJson(id: page, nom: 'Plat $page')],
            currentPage: page,
            lastPage: 2,
          ),
        );
      });

      final menu = await container.read(menuRepositoryProvider).menu();

      expect(menu.categories.single.nom, 'Plats');
      expect([for (final item in menu.items) item.nom], ['Plat 1', 'Plat 2']);
      expect(server.requestsTo('GET', '/menu-items').first.queryParameters, {
        'per_page': 100,
        'page': 1,
      });
    });

    test('les tables', () async {
      server.on(
        'GET',
        '/tables',
        FakeResponse(200, {
          'data': [tableJson(), tableJson(id: 2, numero: 2, statut: 'occupee')],
        }),
      );

      final tables = await container.read(tablesRepositoryProvider).list();

      expect([for (final table in tables) table.numero], [1, 2]);
      expect(tables.last.statut.label, 'Occupée');
    });
  });
}
