import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/app.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/riverpod_retry.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';

// Parcours du serveur dans l'app entière : plan de salle, prise de commande,
// liste de ses commandes, détail et changements de statut.
void main() {
  late FakeServer server;
  late FakeTokenStorage storage;

  setUp(() {
    server = FakeServer();
    storage = FakeTokenStorage(validSession);
    server
      ..on('GET', '/me', FakeResponse(200, {'data': userJson()}))
      ..on(
        'GET',
        '/tables',
        FakeResponse(200, {
          'data': [
            tableJson(),
            tableJson(id: 2, numero: 2, capacite: 2, statut: 'occupee'),
          ],
        }),
      )
      ..on(
        'GET',
        '/categories',
        FakeResponse(200, {
          'data': [categoryJson(), categoryJson(id: 2, nom: 'Boissons')],
        }),
      )
      ..on(
        'GET',
        '/menu-items',
        FakeResponse(
          200,
          pageJson([
            menuItemJson(),
            menuItemJson(
              id: 2,
              nom: 'Jus de gingembre',
              prix: 2,
              categoryId: 2,
              categoryNom: 'Boissons',
            ),
            menuItemJson(id: 3, nom: 'Poisson grillé', disponible: false),
          ]),
        ),
      );
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: noAutomaticRetry,
        overrides: testOverrides(server: server, storage: storage),
        child: const FurahaApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('le serveur arrive sur le plan de salle', (tester) async {
    await pumpApp(tester);

    expect(find.text('Table 1'), findsOneWidget);
    expect(find.text('4 places'), findsOneWidget);
    expect(find.text('Libre'), findsOneWidget);
    expect(find.text('Occupée'), findsOneWidget);
    expect(find.text('À emporter'), findsOneWidget);
  });

  testWidgets('prise de commande pour une table, puis détail', (tester) async {
    server
      ..on('POST', '/orders', FakeResponse(201, {'data': orderJson(id: 42)}))
      ..on('GET', '/orders/42', FakeResponse(200, {'data': orderJson(id: 42)}))
      ..on('GET', '/orders', FakeResponse(200, pageJson([orderJson(id: 42)])));
    await pumpApp(tester);

    await tap(tester, find.text('Table 1'));

    // Le menu s'affiche ; le plat épuisé est signalé.
    expect(find.text('Poulet braisé'), findsOneWidget);
    expect(find.text('${formatMoney(12.5)} · Épuisé'), findsOneWidget);

    await tap(tester, find.byTooltip('Ajouter Poulet braisé'));
    await tap(tester, find.byTooltip('Ajouter Poulet braisé'));
    expect(find.text('2 articles'), findsOneWidget);
    expect(find.text('Panier (2)'), findsOneWidget);

    await tap(tester, find.text('Envoyer en cuisine'));

    expect(server.requestsTo('POST', '/orders').single.data, {
      'type': 'sur_place',
      'restaurant_table_id': 1,
      'items': [
        {'menu_item_id': 1, 'quantite': 2},
      ],
    });
    expect(find.text('Commande n°${nbsp}42'), findsOneWidget);
    expect(find.text('Commande envoyée en cuisine.'), findsOneWidget);
  });

  testWidgets('filtre par catégorie et recherche sans accents', (tester) async {
    await pumpApp(tester);
    await tap(tester, find.text('Table 1'));

    await tap(tester, find.widgetWithText(ChoiceChip, 'Boissons'));
    expect(find.text('Jus de gingembre'), findsOneWidget);
    expect(find.text('Poulet braisé'), findsNothing);

    await tap(tester, find.widgetWithText(ChoiceChip, 'Tout'));
    await tester.enterText(find.byType(TextField), 'braise');
    await tester.pumpAndSettle();
    expect(find.text('Poulet braisé'), findsOneWidget);
    expect(find.text('Jus de gingembre'), findsNothing);
  });

  testWidgets('à emporter : le nom du client est demandé', (tester) async {
    server.on(
      'POST',
      '/orders',
      FakeResponse(201, {
        'data': orderJson(id: 43, type: 'emporter', tableId: null),
      }),
    );
    server.on(
      'GET',
      '/orders/43',
      FakeResponse(200, {
        'data': orderJson(id: 43, type: 'emporter', tableId: null),
      }),
    );
    server.on('GET', '/orders', FakeResponse(200, pageJson(const [])));
    await pumpApp(tester);

    await tap(tester, find.text('À emporter'));
    await tap(tester, find.byTooltip('Ajouter Jus de gingembre'));
    await tap(tester, find.text('Envoyer en cuisine'));

    expect(find.text('Indiquez le nom du client.'), findsOneWidget);
    expect(server.requestsTo('POST', '/orders'), isEmpty);

    await tester.enterText(
      find.widgetWithText(TextField, 'Nom du client'),
      'Mme Kalala',
    );
    await tap(tester, find.text('Envoyer en cuisine'));

    final body = server.requestsTo('POST', '/orders').single.data as Map;
    expect(body['type'], 'emporter');
    expect(body['nom_client'], 'Mme Kalala');
    expect(body.containsKey('restaurant_table_id'), isFalse);
  });

  testWidgets('erreur 422 : le message précis, pas le message général', (
    tester,
  ) async {
    server.on(
      'POST',
      '/orders',
      const FakeResponse(422, {
        'message': 'Le plat n’est pas disponible. (and 1 more error)',
        'errors': {
          'items': ['Le plat « Poulet braisé » n’est pas disponible.'],
        },
      }),
    );
    await pumpApp(tester);

    await tap(tester, find.text('Table 1'));
    await tap(tester, find.byTooltip('Ajouter Poulet braisé'));
    await tap(tester, find.text('Envoyer en cuisine'));

    expect(
      find.text('Le plat « Poulet braisé » n’est pas disponible.'),
      findsOneWidget,
    );
    expect(find.textContaining('and 1 more error'), findsNothing);
  });

  testWidgets('mes commandes : détail puis « servie »', (tester) async {
    server
      ..on(
        'GET',
        '/orders',
        FakeResponse(200, pageJson([orderJson(id: 7, statut: 'prete')])),
      )
      ..on(
        'GET',
        '/orders/7',
        FakeResponse(200, {'data': orderJson(id: 7, statut: 'prete')}),
      )
      ..on(
        'PATCH',
        '/orders/7/status',
        FakeResponse(200, {'data': orderJson(id: 7, statut: 'servie')}),
      );
    await pumpApp(tester);

    await tap(tester, find.text('Commandes'));
    expect(find.text('Prête'), findsOneWidget);
    // La liste (la pastille de l'onglet fait aussi sa propre requête).
    expect(
      server
          .requestsTo('GET', '/orders')
          .map((request) => request.queryParameters),
      anyElement(
        equals({
          'statut': 'a_valider,en_attente,en_preparation,prete',
          'page': 1,
          'per_page': 20,
        }),
      ),
    );

    await tap(tester, find.text('Table 1'));
    await tap(tester, find.text('Marquer comme servie'));

    expect(server.requestsTo('PATCH', '/orders/7/status').single.data, {
      'statut': 'servie',
    });
    expect(find.text('Servie'), findsWidgets);
    expect(find.text('Commande servie.'), findsOneWidget);
    expect(find.text('Marquer comme servie'), findsNothing);
  });

  testWidgets('annulation : une confirmation est demandée', (tester) async {
    server
      ..on('GET', '/orders', FakeResponse(200, pageJson([orderJson(id: 8)])))
      ..on('GET', '/orders/8', FakeResponse(200, {'data': orderJson(id: 8)}))
      ..on(
        'PATCH',
        '/orders/8/status',
        FakeResponse(200, {'data': orderJson(id: 8, statut: 'annulee')}),
      );
    await pumpApp(tester);
    await tap(tester, find.text('Commandes'));
    await tap(tester, find.text('Table 1'));

    await tap(tester, find.text('Annuler la commande'));
    await tap(tester, find.text('Garder la commande'));
    expect(server.requestsTo('PATCH', '/orders/8/status'), isEmpty);

    await tap(tester, find.text('Annuler la commande'));
    await tap(tester, find.widgetWithText(FilledButton, 'Annuler la commande'));
    expect(server.requestsTo('PATCH', '/orders/8/status').single.data, {
      'statut': 'annulee',
    });
    expect(find.text('Commande annulée.'), findsOneWidget);
  });

  testWidgets('modifier les articles d’une commande en attente', (
    tester,
  ) async {
    server
      ..on('GET', '/orders', FakeResponse(200, pageJson([orderJson(id: 9)])))
      ..on('GET', '/orders/9', FakeResponse(200, {'data': orderJson(id: 9)}))
      ..on(
        'PUT',
        '/orders/9',
        FakeResponse(200, {
          'data': orderJson(
            id: 9,
            items: [orderLineJson(quantite: 3)],
            total: 37.5,
          ),
        }),
      );
    await pumpApp(tester);
    await tap(tester, find.text('Commandes'));
    await tap(tester, find.text('Table 1'));

    await tap(tester, find.text('Modifier les articles'));
    expect(find.text('Panier (2)'), findsOneWidget);

    await tap(tester, find.byTooltip('Ajouter Poulet braisé'));
    await tap(tester, find.text('Enregistrer'));

    expect(server.requestsTo('PUT', '/orders/9').single.data, {
      'items': [
        {'menu_item_id': 1, 'quantite': 3},
      ],
    });
    // Retour au détail, mis à jour sans nouvel appel.
    expect(find.text('Commande modifiée.'), findsOneWidget);
    expect(find.text(formatMoney(37.5)), findsWidgets);
  });
}
