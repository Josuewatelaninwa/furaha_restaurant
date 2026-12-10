import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/app.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/riverpod_retry.dart';
import 'package:furaha_restaurant/features/caisse/domain/payment.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';

// L'espace Caisse dans l'app entière : encaissement, ticket de caisse,
// facture et journal.
void main() {
  late FakeServer server;
  late FakePdfTools pdfTools;

  final served = orderJson(id: 10, statut: 'servie', total: 25);
  final paid = orderJson(id: 10, statut: 'payee', total: 25, montantPaye: 25);

  setUp(() {
    server = FakeServer()
      ..on(
        'GET',
        '/me',
        FakeResponse(200, {'data': userJson(role: 'caissier')}),
      )
      ..on('GET', '/orders', FakeResponse(200, pageJson([served])))
      ..on('GET', '/orders/10', FakeResponse(200, {'data': served}))
      ..on('GET', '/service-calls', FakeResponse(200, pageJson(const [])));
    pdfTools = FakePdfTools();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: noAutomaticRetry,
        overrides: testOverrides(
          server: server,
          storage: FakeTokenStorage(validSession),
          pdfTools: pdfTools,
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

  Future<void> openPayment(WidgetTester tester) async {
    await pumpApp(tester);
    await tap(tester, find.text('Table 1'));
    await tap(tester, find.text('Encaisser'));
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  test('lecture des montants tapés', () {
    expect(parseAmountInCents('12,50'), 1250);
    expect(parseAmountInCents('12.5'), 1250);
    expect(parseAmountInCents('1 200'), 120000);
    expect(parseAmountInCents('3'), 300);
    expect(parseAmountInCents('12,345'), isNull);
    expect(parseAmountInCents('douze'), isNull);
    expect(amountForInput(1234.5), '1234,50');
  });

  testWidgets('la caisse s’ouvre sur les commandes à encaisser', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.text('Caisse'), findsOneWidget);
    expect(
      server
          .requestsTo('GET', '/orders')
          .map((request) => request.queryParameters['statut']),
      contains('servie'),
    );
  });

  testWidgets('encaisser en espèces, avec la monnaie à rendre', (tester) async {
    server.on(
      'POST',
      '/orders/10/payments',
      FakeResponse(201, {'data': paymentJson(rendu: 5)}),
    );
    await openPayment(tester);

    final amount = tester.widget<TextField>(field('Montant encaissé'));
    expect(amount.controller?.text, '25,00');

    await tester.enterText(field('Montant reçu du client (facultatif)'), '30');
    await tester.pumpAndSettle();
    expect(
      find.text('Monnaie à rendre$nbsp: ${formatMoney(5)}'),
      findsOneWidget,
    );

    // Après le paiement, l'API renvoie la commande payée.
    server.on('GET', '/orders/10', FakeResponse(200, {'data': paid}));
    await tap(tester, find.widgetWithText(FilledButton, 'Encaisser'));

    expect(server.requestsTo('POST', '/orders/10/payments').single.data, {
      'mode': 'especes',
      'montant': 25.0,
      'montant_recu': 30.0,
    });
    expect(find.text('Commande payée'), findsOneWidget);
    expect(
      find.text('Monnaie à rendre$nbsp: ${formatMoney(5)}'),
      findsOneWidget,
    );
    // La commande est payée : ticket de caisse et facture proposés.
    expect(find.text('Ticket de caisse'), findsOneWidget);
    expect(find.text('Facture'), findsOneWidget);
  });

  testWidgets('paiement partagé par carte', (tester) async {
    server.on(
      'POST',
      '/orders/10/payments',
      FakeResponse(201, {'data': paymentJson(montant: 10, mode: 'carte')}),
    );
    await openPayment(tester);

    await tap(tester, find.text('Carte'));
    await tester.enterText(field('Montant encaissé'), '10');
    server.on(
      'GET',
      '/orders/10',
      FakeResponse(200, {
        'data': orderJson(id: 10, statut: 'servie', total: 25, montantPaye: 10),
      }),
    );
    await tap(tester, find.widgetWithText(FilledButton, 'Encaisser'));

    expect(server.requestsTo('POST', '/orders/10/payments').single.data, {
      'mode': 'carte',
      'montant': 10.0,
    });
    expect(find.text('Paiement enregistré'), findsOneWidget);
    expect(find.text('Reste à payer$nbsp: ${formatMoney(15)}'), findsOneWidget);
    final amount = tester.widget<TextField>(field('Montant encaissé'));
    expect(amount.controller?.text, '15,00');
  });

  testWidgets('montant trop élevé : erreur sous le champ, aucun envoi', (
    tester,
  ) async {
    await openPayment(tester);

    await tester.enterText(field('Montant encaissé'), '30');
    await tap(tester, find.widgetWithText(FilledButton, 'Encaisser'));

    expect(
      find.text('Le montant dépasse le reste à payer (${formatMoney(25)}).'),
      findsOneWidget,
    );
    expect(server.requestsTo('POST', '/orders/10/payments'), isEmpty);
  });

  testWidgets('erreur 422 : le message du serveur sous le champ', (
    tester,
  ) async {
    server.on(
      'POST',
      '/orders/10/payments',
      const FakeResponse(422, {
        'message': 'Le montant dépasse le reste à payer de 20.00.',
        'errors': {
          'montant': ['Le montant dépasse le reste à payer de 20.00.'],
        },
      }),
    );
    await openPayment(tester);

    await tap(tester, find.widgetWithText(FilledButton, 'Encaisser'));

    expect(
      find.text('Le montant dépasse le reste à payer de 20.00.'),
      findsOneWidget,
    );
  });

  testWidgets('ticket de caisse PDF : affichage, impression et partage', (
    tester,
  ) async {
    server
      ..on('GET', '/orders', FakeResponse(200, pageJson([paid])))
      ..on('GET', '/orders/10', FakeResponse(200, {'data': paid}))
      ..on('GET', '/orders/10/receipt', FakeResponse(200, fakePdf));
    await pumpApp(tester);
    await tap(tester, find.text('Table 1'));

    await tap(tester, find.text('Ticket de caisse'));

    expect(server.requestsTo('GET', '/orders/10/receipt'), hasLength(1));
    expect(find.text('Ticket de caisse'), findsOneWidget);
    expect(find.text('Commande n°${nbsp}10'), findsOneWidget);
    expect(pdfTools.rasterized.single, fakePdf);
    expect(find.byType(Image), findsOneWidget);

    await tap(tester, find.byTooltip('Imprimer'));
    await tap(tester, find.byTooltip('Partager'));
    expect(pdfTools.printed, ['Ticket de caisse – Commande n°${nbsp}10']);
    expect(pdfTools.shared, ['ticket-commande-10.pdf']);
  });

  testWidgets('facture PDF : affichage, impression et partage', (tester) async {
    server
      ..on('GET', '/orders', FakeResponse(200, pageJson([paid])))
      ..on('GET', '/orders/10', FakeResponse(200, {'data': paid}))
      ..on('GET', '/orders/10/invoice', FakeResponse(200, fakePdf));
    // Une fenêtre haute : tous les boutons du détail sont construits.
    tester.view
      ..physicalSize = const Size(800, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    await tap(tester, find.text('Table 1'));

    await tap(tester, find.text('Facture'));

    expect(server.requestsTo('GET', '/orders/10/invoice'), hasLength(1));
    expect(server.requestsTo('GET', '/orders/10/receipt'), isEmpty);
    expect(find.text('Facture'), findsOneWidget);
    expect(find.text('Commande n°${nbsp}10'), findsOneWidget);
    expect(pdfTools.rasterized.single, fakePdf);

    await tap(tester, find.byTooltip('Imprimer'));
    await tap(tester, find.byTooltip('Partager'));
    expect(pdfTools.printed, ['Facture – Commande n°${nbsp}10']);
    expect(pdfTools.shared, ['facture-commande-10.pdf']);
  });

  testWidgets(
    'après l’encaissement : la facture remplace l’écran de paiement',
    (tester) async {
      server
        ..on(
          'POST',
          '/orders/10/payments',
          FakeResponse(201, {'data': paymentJson()}),
        )
        ..on('GET', '/orders/10/invoice', FakeResponse(200, fakePdf));
      await openPayment(tester);
      server.on('GET', '/orders/10', FakeResponse(200, {'data': paid}));
      await tap(tester, find.widgetWithText(FilledButton, 'Encaisser'));

      await tap(tester, find.text('Facture'));

      expect(find.text('Commande n°${nbsp}10'), findsOneWidget);
      expect(server.requestsTo('GET', '/orders/10/invoice'), hasLength(1));
      // Retour : le détail de la commande, pas l'écran de paiement.
      // Le bouton retour de la barre (son infobulle, en français).
      await tap(tester, find.byTooltip('Retour'));
      expect(find.text('Commande payée'), findsNothing);
      expect(find.text('Ticket de caisse'), findsOneWidget);
    },
  );

  testWidgets('ticket refusé (409) : le message de l’API', (tester) async {
    server
      ..on('GET', '/orders', FakeResponse(200, pageJson([paid])))
      ..on('GET', '/orders/10', FakeResponse(200, {'data': paid}))
      ..on(
        'GET',
        '/orders/10/receipt',
        const FakeResponse(409, {
          'message':
              'Le reçu est disponible uniquement pour une commande payée.',
        }),
      );
    await pumpApp(tester);
    await tap(tester, find.text('Table 1'));

    await tap(tester, find.text('Ticket de caisse'));

    expect(
      find.text('Le reçu est disponible uniquement pour une commande payée.'),
      findsOneWidget,
    );
    expect(find.text('Réessayer'), findsOneWidget);
  });

  testWidgets('journal de caisse et rapport PDF', (tester) async {
    server
      ..on(
        'GET',
        '/payments/summary',
        const FakeResponse(200, {
          'data': {
            'date_from': '2026-12-03',
            'date_to': '2026-12-03',
            'total_encaisse': 45,
            'nombre_paiements': 3,
            'par_mode': {
              'especes': {'montant': 25, 'nombre_paiements': 1},
              'carte': {'montant': 20, 'nombre_paiements': 2},
              'mobile_money': {'montant': 0, 'nombre_paiements': 0},
            },
          },
        }),
      )
      ..on('GET', '/reports/cash', FakeResponse(200, fakePdf));
    await pumpApp(tester);

    await tap(tester, find.text('Journal'));

    expect(find.text(formatMoney(45)), findsOneWidget);
    expect(find.text('3 paiements'), findsOneWidget);
    expect(find.text('2 paiements'), findsOneWidget);
    final today = server.requestsTo('GET', '/payments/summary').single;
    expect(
      today.queryParameters['date_from'],
      today.queryParameters['date_to'],
    );

    await tap(tester, find.text('Rapport de caisse (PDF)'));

    expect(find.text('Rapport de caisse'), findsOneWidget);
    expect(
      server.requestsTo('GET', '/reports/cash').single.queryParameters,
      today.queryParameters,
    );
    expect(pdfTools.rasterized, hasLength(1));
  });
}
