import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/app.dart';
import 'package:furaha_restaurant/core/riverpod_retry.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';

// L'espace Cuisine dans l'app entière : file en temps réel et disponibilité
// des plats.
void main() {
  late FakeServer server;
  late FakeRealtimeClient realtime;

  final waiting = orderJson(
    id: 1,
    statut: 'en_attente',
    items: [orderLineJson(note: 'Sans piment')],
  );
  final cooking = orderJson(id: 2, statut: 'en_preparation', tableNumero: 2);

  setUp(() {
    server = FakeServer()
      ..on(
        'GET',
        '/me',
        FakeResponse(200, {'data': userJson(role: 'cuisinier')}),
      )
      ..on('GET', '/orders', FakeResponse(200, pageJson([waiting, cooking])));
    realtime = FakeRealtimeClient();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: noAutomaticRetry,
        overrides: testOverrides(
          server: server,
          storage: FakeTokenStorage(validSession),
          realtime: realtime,
        ),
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

  testWidgets('la file : à préparer et en préparation, plus anciennes en '
      'premier', (tester) async {
    await pumpApp(tester);

    expect(find.text('File de la cuisine'), findsOneWidget);
    expect(find.text('À préparer (1)'), findsOneWidget);
    expect(find.text('En préparation (1)'), findsOneWidget);
    expect(find.text('Sans piment'), findsOneWidget);
    // Commande créée à 8 h 30, il est 9 h : 30 minutes d'attente.
    expect(find.text('30 min'), findsWidgets);
    expect(server.requestsTo('GET', '/orders').single.queryParameters, {
      'statut': 'en_attente,en_preparation',
      'page': 1,
      'per_page': 100,
    });
  });

  testWidgets('commencer puis terminer une préparation', (tester) async {
    server
      ..on(
        'PATCH',
        '/orders/1/status',
        FakeResponse(200, {'data': orderJson(id: 1, statut: 'en_preparation')}),
      )
      ..on(
        'PATCH',
        '/orders/2/status',
        FakeResponse(200, {'data': orderJson(id: 2, statut: 'prete')}),
      );
    await pumpApp(tester);

    await tap(tester, find.text('Commencer la préparation'));
    expect(server.requestsTo('PATCH', '/orders/1/status').single.data, {
      'statut': 'en_preparation',
    });

    await tap(tester, find.text('Marquer comme prête'));
    expect(server.requestsTo('PATCH', '/orders/2/status').single.data, {
      'statut': 'prete',
    });
    expect(find.text('Table 2 : commande prête.'), findsOneWidget);
    // La file est rechargée après chaque action.
    expect(server.requestsTo('GET', '/orders').length, greaterThan(2));
  });

  testWidgets('commande validée : notification en cuisine', (tester) async {
    await pumpApp(tester);

    realtime.emit('commande.statut-modifie', {
      'commande': orderJson(id: 3, statut: 'en_attente', tableNumero: 5),
      'ancien_statut': 'a_valider',
    });
    await tester.pumpAndSettle();

    expect(find.text('Nouvelle commande en cuisine · Table 5'), findsOneWidget);
  });

  group('disponibilité des plats', () {
    setUp(() {
      server
        ..on(
          'GET',
          '/categories',
          FakeResponse(200, {
            'data': [categoryJson()],
          }),
        )
        ..on(
          'GET',
          '/menu-items',
          FakeResponse(200, pageJson([menuItemJson()])),
        );
    });

    testWidgets('signaler un plat épuisé', (tester) async {
      server.on(
        'PATCH',
        '/menu-items/1/availability',
        FakeResponse(200, {'data': menuItemJson(disponible: false)}),
      );
      await pumpApp(tester);
      await tap(tester, find.text('Menu'));

      await tap(tester, find.byType(Switch));

      expect(
        server.requestsTo('PATCH', '/menu-items/1/availability').single.data,
        {'disponible': false},
      );
      expect(
        find.text('Poulet braisé est signalé comme épuisé.'),
        findsOneWidget,
      );
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    });

    testWidgets('refus de l’API : l’interrupteur revient en place', (
      tester,
    ) async {
      server.on(
        'PATCH',
        '/menu-items/1/availability',
        const FakeResponse(403, {'message': 'Action non autorisée.'}),
      );
      await pumpApp(tester);
      await tap(tester, find.text('Menu'));

      await tap(tester, find.byType(Switch));

      expect(find.text('Action non autorisée.'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    });
  });
}
