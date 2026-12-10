import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/app.dart';
import 'package:furaha_restaurant/app/router.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/riverpod_retry.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';

// Ticket de caisse et facture d'une commande : boutons présents seulement
// sur une commande payée, et seulement pour les rôles autorisés par l'API
// (administration, caisse, service en salle ; pas la cuisine).
void main() {
  const ticket = 'Ticket de caisse';
  const invoice = 'Facture';

  test('règle : commande payée, et rôle autorisé par l’API', () {
    for (final status in OrderStatus.values) {
      final order = Order.fromJson(
        orderJson(statut: status.apiValue, montantPaye: 25),
      );
      for (final role in UserRole.values) {
        expect(
          order.hasDocumentsFor(role),
          status == OrderStatus.payee && role != UserRole.cuisinier,
          reason: '${status.apiValue} / ${role.apiValue}',
        );
      }
    }
  });

  late FakeServer server;

  setUp(() {
    server = FakeServer()
      ..on('GET', '/tables', const FakeResponse(200, {'data': []}))
      ..on('GET', '/orders', FakeResponse(200, pageJson([])))
      ..on('GET', '/service-calls', FakeResponse(200, pageJson([])))
      ..on('GET', '/reservations', FakeResponse(200, pageJson([])))
      ..on('GET', '/menu-items', FakeResponse(200, pageJson([])))
      ..on('GET', '/categories', const FakeResponse(200, {'data': []}));
  });

  /// Ouvre l'app pour [role], puis le détail de la commande n° 10, au
  /// statut [statut].
  Future<void> openOrder(
    WidgetTester tester, {
    required UserRole role,
    required String statut,
    double width = 800,
  }) async {
    server
      ..on(
        'GET',
        '/me',
        FakeResponse(200, {'data': userJson(role: role.apiValue)}),
      )
      ..on(
        'GET',
        '/orders/10',
        FakeResponse(200, {
          'data': orderJson(
            statut: statut,
            montantPaye: statut == 'payee' ? 25 : 0,
          ),
        }),
      );
    tester.view
      ..physicalSize = Size(width, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: noAutomaticRetry,
        overrides: testOverrides(
          server: server,
          storage: FakeTokenStorage(validSession),
        ),
        child: const FurahaApp(),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(FurahaApp)),
    );
    unawaited(container.read(routerProvider).push(AppRoutes.order(role, 10)));
    await tester.pumpAndSettle();
    expect(find.text('Commande n°${nbsp}10'), findsOneWidget);
  }

  for (final role in [UserRole.admin, UserRole.caissier, UserRole.serveur]) {
    testWidgets('${role.spaceLabel} : les deux boutons sur une commande '
        'payée', (tester) async {
      await openOrder(tester, role: role, statut: 'payee');

      expect(find.widgetWithText(OutlinedButton, ticket), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, invoice), findsOneWidget);
    });

    testWidgets('${role.spaceLabel} : aucun bouton sur une commande servie, '
        'pas encore payée', (tester) async {
      await openOrder(tester, role: role, statut: 'servie');

      expect(find.text(ticket), findsNothing);
      expect(find.text(invoice), findsNothing);
    });
  }

  testWidgets('Cuisine : aucun bouton, même sur une commande payée', (
    tester,
  ) async {
    await openOrder(tester, role: UserRole.cuisinier, statut: 'payee');

    expect(find.text(ticket), findsNothing);
    expect(find.text(invoice), findsNothing);
  });

  for (final statut in ['en_attente', 'prete', 'annulee']) {
    testWidgets('commande « $statut » : aucun bouton', (tester) async {
      await openOrder(tester, role: UserRole.admin, statut: statut);

      expect(find.text(ticket), findsNothing);
      expect(find.text(invoice), findsNothing);
    });
  }

  testWidgets('facture refusée par l’API : son message, et « Réessayer »', (
    tester,
  ) async {
    const refusal =
        'Vous ne pouvez consulter que les factures de vos propres commandes.';
    server.on(
      'GET',
      '/orders/10/invoice',
      const FakeResponse(403, {'message': refusal}),
    );
    await openOrder(tester, role: UserRole.serveur, statut: 'payee');

    await tester.tap(find.text(invoice));
    await tester.pumpAndSettle();

    expect(find.text(refusal), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
  });

  testWidgets('petit téléphone (360 pixels) : boutons et visualiseur sans '
      'débordement', (tester) async {
    server.on('GET', '/orders/10/invoice', FakeResponse(200, fakePdf));
    await openOrder(
      tester,
      role: UserRole.caissier,
      statut: 'payee',
      width: 360,
    );

    await tester.ensureVisible(find.text(invoice));
    await tester.tap(find.text(invoice));
    await tester.pumpAndSettle();

    expect(find.text('Commande n°${nbsp}10'), findsOneWidget);
    expect(find.byTooltip('Imprimer'), findsOneWidget);
    expect(find.byTooltip('Partager'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
