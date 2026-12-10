import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/app.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/core/riverpod_retry.dart';
import 'package:furaha_restaurant/features/admin/presentation/dashboard_screen.dart';
import 'package:furaha_restaurant/features/admin/presentation/widgets/dashboard_widgets.dart';
import 'package:furaha_restaurant/features/appels/presentation/service_calls_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';

// L'espace Administration dans l'app entière : bilan, commandes, menu,
// tables et comptes.
void main() {
  late FakeServer server;
  late FakePdfTools pdfTools;

  setUp(() {
    server = FakeServer()
      ..on('GET', '/me', FakeResponse(200, {'data': userJson(role: 'admin')}))
      ..on('GET', '/stats/summary', FakeResponse(200, statsSummaryJson()))
      ..on(
        'GET',
        '/stats/sales-by-day',
        FakeResponse(200, salesByDayJson([0, 50, 0, 80, 120, 40, 100])),
      )
      ..on('GET', '/stats/top-items', FakeResponse(200, topItemsJson()))
      ..on(
        'GET',
        '/orders',
        FakeResponse(
          200,
          pageJson([orderJson(id: 10, statut: 'a_valider', origine: 'qr')]),
        ),
      )
      ..on(
        'GET',
        '/service-calls',
        FakeResponse(200, pageJson([serviceCallJson()])),
      )
      ..on(
        'GET',
        '/categories',
        FakeResponse(200, {
          'data': [categoryJson()],
        }),
      )
      ..on('GET', '/menu-items', FakeResponse(200, pageJson([menuItemJson()])))
      ..on(
        'GET',
        '/tables',
        FakeResponse(200, {
          'data': [tableJson(qrUrl: 'http://api.test/commande/abc')],
        }),
      )
      ..on(
        'GET',
        '/users',
        FakeResponse(
          200,
          pageJson([
            userJson(role: 'admin'),
            userJson(
              id: 2,
              name: 'Neema Kahindo',
              email: 'neema@furaha.test',
              role: 'caissier',
              actif: false,
            ),
          ]),
        ),
      );
    pdfTools = FakePdfTools();
  });

  Future<void> pumpApp(WidgetTester tester, {double width = 800}) async {
    // Une fenêtre haute : tout le bilan est construit sans défilement.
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

  /// Un onglet de la barre de navigation.
  Finder tab(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  Finder field(String label) => find.widgetWithText(TextField, label);

  group('outils du bilan', () {
    test('graduations rondes', () {
      expect(niceCeiling(0), 10);
      expect(niceCeiling(120), 200);
      expect(niceCeiling(230), 250);
      expect(niceCeiling(4100), 5000);
      expect(niceCeiling(125000), 200000);
    });

    test('périodes en dates de l’API', () {
      final now = DateTime(2026, 12, 3, 10);
      expect(StatsPeriod.today.rangeAt(now), ('2026-12-03', '2026-12-03'));
      expect(StatsPeriod.week.rangeAt(now), ('2026-11-27', '2026-12-03'));
      expect(StatsPeriod.month.rangeAt(now), ('2026-11-04', '2026-12-03'));
    });
  });

  testWidgets('le bilan : chiffres clés, variations et meilleures ventes', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.text('Tableau de bord'), findsOneWidget);
    expect(find.text(formatMoney(125000)), findsOneWidget);
    expect(find.text('+12,5$nbsp% par rapport à hier'), findsOneWidget);
    expect(find.text('-5$nbsp% par rapport à hier'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    expect(find.text('3$nbsp/${nbsp}12'), findsOneWidget);
    expect(find.text('4,5$nbsp%'), findsOneWidget);
    expect(find.text('1. Poulet braisé'), findsOneWidget);
    expect(find.text('12 vendus'), findsOneWidget);
    expect(find.text('1 vendu'), findsOneWidget);
    expect(server.requestsTo('GET', '/stats/summary').single.queryParameters, {
      'date_from': '2026-12-03',
      'date_to': '2026-12-03',
    });
    // Une seule journée : pas de graphique.
    expect(find.text('Ventes par jour'), findsNothing);
    // La pastille de l'onglet Commandes : une commande QR à valider.
    expect(
      find.descendant(of: find.byType(NavigationBar), matching: find.text('1')),
      findsOneWidget,
    );
  });

  testWidgets('7 jours : graphique des ventes, détail au toucher et tableau', (
    tester,
  ) async {
    await pumpApp(tester);

    await tap(tester, find.text('7 jours'));

    expect(
      server.requestsTo('GET', '/stats/sales-by-day').last.queryParameters,
      {'date_from': '2026-11-27', 'date_to': '2026-12-03'},
    );
    expect(find.text('Ventes par jour'), findsOneWidget);
    expect(
      find.text('Meilleur jour$nbsp: mar. 1${nbsp}déc. · ${formatMoney(120)}'),
      findsOneWidget,
    );
    expect(find.byType(DailySalesChart), findsOneWidget);
    // Chaque colonne annonce son jour au toucher.
    expect(
      find.byTooltip(
        'mar. 1${nbsp}déc.$nbsp: ${formatMoney(120)} · 3 commandes',
      ),
      findsOneWidget,
    );

    await tap(tester, find.text('Détail par jour'));
    expect(find.text('ven. 27${nbsp}nov.'), findsOneWidget);
  });

  testWidgets('petit téléphone (360 pixels) : aucun onglet ne déborde', (
    tester,
  ) async {
    await pumpApp(tester, width: 360);
    await tap(tester, find.text('30 jours'));
    // Six onglets ne laissent que 60 pixels chacun : sous 600 pixels, la
    // barre ne montre que les icônes (les noms ne tiendraient pas).
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).labelBehavior,
      NavigationDestinationLabelBehavior.alwaysHide,
    );
    // Un débordement ferait échouer le test (rayures jaunes et noires).
    for (final icon in [
      Icons.receipt_long_outlined,
      Icons.event_note_outlined,
      Icons.restaurant_menu_outlined,
      Icons.table_restaurant_outlined,
      Icons.group_outlined,
      Icons.insights_outlined,
    ]) {
      await tap(
        tester,
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.byIcon(icon),
        ),
      );
    }
    expect(find.text('Tableau de bord'), findsOneWidget);
  });

  testWidgets('coupure réseau : message clair, puis « Réessayer »', (
    tester,
  ) async {
    server.on('GET', '/stats/summary', const FakeResponse.networkError());
    await pumpApp(tester);

    expect(find.text(ApiException.networkMessage), findsOneWidget);

    // Le réseau revient : « Réessayer » recharge le bilan.
    server.on('GET', '/stats/summary', FakeResponse(200, statsSummaryJson()));
    await tap(tester, find.text('Réessayer'));
    expect(find.text(formatMoney(125000)), findsOneWidget);
  });

  testWidgets('rapport du jour en PDF', (tester) async {
    server.on('GET', '/reports/daily', FakeResponse(200, fakePdf));
    await pumpApp(tester);

    await tap(tester, find.text('Rapport du jour (PDF)'));

    expect(find.text('Rapport du jour'), findsOneWidget);
    expect(server.requestsTo('GET', '/reports/daily').single.queryParameters, {
      'date': '2026-12-03',
    });
    expect(pdfTools.rasterized.single, fakePdf);
  });

  testWidgets('appels des tables depuis le bilan', (tester) async {
    await pumpApp(tester);
    expect(find.text('1 appel en attente'), findsOneWidget);

    await tap(tester, find.text('Appels des tables'));

    expect(find.text('Appels'), findsOneWidget);
    expect(find.byType(ServiceCallCard), findsOneWidget);
  });

  testWidgets('commandes : détail avec les actions de l’administration', (
    tester,
  ) async {
    server.on(
      'GET',
      '/orders/10',
      FakeResponse(200, {
        'data': orderJson(id: 10, statut: 'a_valider', origine: 'qr'),
      }),
    );
    await pumpApp(tester);

    await tap(tester, tab('Commandes'));
    await tap(tester, find.text('Table 1'));

    expect(find.text('Valider la commande'), findsOneWidget);
    expect(find.text('Refuser la commande'), findsOneWidget);
  });

  group('menu', () {
    testWidgets('ajouter un plat', (tester) async {
      server.on(
        'POST',
        '/menu-items',
        FakeResponse(201, {
          'data': menuItemJson(id: 2, nom: 'Sambusa', prix: 2.5),
        }),
      );
      await pumpApp(tester);
      await tap(tester, tab('Menu'));
      expect(find.text('Poulet braisé'), findsOneWidget);

      await tap(tester, find.text('Nouveau plat'));
      await tester.enterText(field('Nom du plat'), 'Sambusa');
      await tester.enterText(field('Prix'), '2,50');
      await tap(tester, find.text('Enregistrer'));

      expect(server.requestsTo('POST', '/menu-items').single.data, {
        'category_id': 1,
        'nom': 'Sambusa',
        'description': null,
        'prix': 2.5,
        'disponible': true,
      });
      expect(find.text('Sambusa est ajouté au menu.'), findsOneWidget);
    });

    testWidgets('prix illisible : erreur sous le champ, aucun envoi', (
      tester,
    ) async {
      await pumpApp(tester);
      await tap(tester, tab('Menu'));

      await tap(tester, find.text('Poulet braisé'));
      await tester.enterText(field('Prix'), 'douze');
      await tap(tester, find.text('Enregistrer'));

      expect(
        find.text('Indiquez un prix valide, par exemple 12,50.'),
        findsOneWidget,
      );
      expect(server.requestsTo('PATCH', '/menu-items/1'), isEmpty);
    });

    testWidgets('suppression refusée (409) : le message de l’API', (
      tester,
    ) async {
      const refusal =
          'Ce plat est lié à une commande. Rendez-le indisponible plutôt '
          'que de le supprimer.';
      server.on(
        'DELETE',
        '/menu-items/1',
        const FakeResponse(409, {'message': refusal}),
      );
      await pumpApp(tester);
      await tap(tester, tab('Menu'));

      await tap(tester, find.text('Poulet braisé'));
      await tap(tester, find.text('Supprimer'));
      await tap(tester, find.widgetWithText(FilledButton, 'Supprimer'));

      expect(server.requestsTo('DELETE', '/menu-items/1'), hasLength(1));
      expect(find.text(refusal), findsOneWidget);
    });

    testWidgets('ajouter une catégorie', (tester) async {
      server.on(
        'POST',
        '/categories',
        FakeResponse(201, {'data': categoryJson(id: 2, nom: 'Boissons')}),
      );
      await pumpApp(tester);
      await tap(tester, tab('Menu'));

      await tap(tester, find.byTooltip('Catégories'));
      expect(find.text('2 plats'), findsOneWidget);
      await tap(tester, find.text('Nouvelle catégorie'));
      await tester.enterText(field('Nom de la catégorie'), 'Boissons');
      await tap(tester, find.text('Enregistrer'));

      expect(server.requestsTo('POST', '/categories').single.data, {
        'nom': 'Boissons',
      });
      expect(
        find.text('Catégorie «${nbsp}Boissons$nbsp» ajoutée.'),
        findsOneWidget,
      );
    });
  });

  group('tables', () {
    testWidgets('ajouter une table : le numéro suivant est proposé', (
      tester,
    ) async {
      server.on(
        'POST',
        '/tables',
        FakeResponse(201, {'data': tableJson(id: 2, numero: 2)}),
      );
      await pumpApp(tester);
      await tap(tester, tab('Tables'));
      expect(find.text('Table 1'), findsOneWidget);

      await tap(tester, find.text('Nouvelle table'));
      await tap(tester, find.text('Enregistrer'));

      expect(server.requestsTo('POST', '/tables').single.data, {
        'numero': 2,
        'capacite': 4,
      });
      expect(
        find.text('Table 2 ajoutée. Touchez-la pour imprimer sa carte QR.'),
        findsOneWidget,
      );
    });

    testWidgets('coupure réseau pendant l’enregistrement : le formulaire '
        'reste ouvert avec le message', (tester) async {
      server.on('POST', '/tables', const FakeResponse.networkError());
      await pumpApp(tester);
      await tap(tester, tab('Tables'));

      await tap(tester, find.text('Nouvelle table'));
      await tap(tester, find.text('Enregistrer'));

      expect(find.text(ApiException.networkMessage), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Enregistrer'), findsOneWidget);
    });

    testWidgets('régénérer un QR code, puis les cartes QR à imprimer', (
      tester,
    ) async {
      server.on(
        'POST',
        '/tables/1/qr-code/regenerate',
        FakeResponse(200, {
          'data': tableJson(qrUrl: 'http://api.test/commande/xyz'),
        }),
      );
      await pumpApp(tester);
      await tap(tester, tab('Tables'));

      await tap(tester, find.text('Table 1'));
      expect(find.text('Copier le lien du QR code'), findsOneWidget);
      await tap(tester, find.text('Régénérer le QR code'));
      await tap(tester, find.text('Régénérer'));

      expect(
        server.requestsTo('POST', '/tables/1/qr-code/regenerate'),
        hasLength(1),
      );
      expect(
        find.text(
          'Nouveau QR code pour la table 1. Imprimez sa nouvelle carte et '
          'remplacez l’ancienne.',
        ),
        findsOneWidget,
      );

      // Les cartes sont fabriquées dans l'app : aucune planche demandée
      // au backend.
      await tap(tester, find.byTooltip('Cartes QR à imprimer'));
      expect(find.text('Cartes QR des tables'), findsOneWidget);
      expect(String.fromCharCodes(pdfTools.rasterized.single.take(4)), '%PDF');
      expect(server.requestsTo('GET', '/tables/qr-codes'), isEmpty);
      expect(find.byTooltip('Wi-Fi des clients'), findsOneWidget);
    });
  });

  group('comptes', () {
    testWidgets('créer un compte : la confirmation est vérifiée avant '
        'l’envoi', (tester) async {
      server.on(
        'POST',
        '/users',
        FakeResponse(201, {
          'data': userJson(
            id: 3,
            name: 'Baraka Musa',
            email: 'baraka@furaha.test',
          ),
        }),
      );
      await pumpApp(tester);
      await tap(tester, tab('Comptes'));
      expect(find.text('Amani Test (vous)'), findsOneWidget);
      expect(find.text('Désactivé'), findsOneWidget);
      expect(server.requestsTo('GET', '/users').single.queryParameters, {
        'sort': 'name',
        'per_page': 100,
      });

      await tap(tester, find.text('Nouveau compte'));
      await tester.enterText(field('Nom complet'), 'Baraka Musa');
      await tester.enterText(field('Adresse e-mail'), 'baraka@furaha.test');
      await tester.enterText(field('Mot de passe'), 'faux-mot-de-passe');
      await tester.enterText(
        field('Confirmation du mot de passe'),
        'autre-mot-de-passe',
      );
      await tap(tester, find.text('Enregistrer'));

      expect(
        find.text('Les deux mots de passe sont différents.'),
        findsOneWidget,
      );
      expect(server.requestsTo('POST', '/users'), isEmpty);

      await tester.enterText(
        field('Confirmation du mot de passe'),
        'faux-mot-de-passe',
      );
      await tap(tester, find.text('Enregistrer'));

      expect(server.requestsTo('POST', '/users').single.data, {
        'name': 'Baraka Musa',
        'email': 'baraka@furaha.test',
        'role': 'serveur',
        'actif': true,
        'password': 'faux-mot-de-passe',
        'password_confirmation': 'faux-mot-de-passe',
      });
      expect(
        find.text(
          'Compte de Baraka Musa créé. Communiquez-lui son mot de passe en '
          'personne.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('son propre compte : ni désactivation ni suppression', (
      tester,
    ) async {
      await pumpApp(tester);
      await tap(tester, tab('Comptes'));

      await tap(tester, find.text('Amani Test (vous)'));

      expect(find.text('Supprimer'), findsNothing);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
        isNull,
      );
      expect(
        find.text('Vous ne pouvez pas désactiver votre propre compte.'),
        findsOneWidget,
      );
    });

    testWidgets('erreur 422 : le message sous le champ, sans mot de passe '
        'envoyé', (tester) async {
      const taken = 'Cette adresse e-mail est déjà utilisée.';
      server.on(
        'PATCH',
        '/users/2',
        const FakeResponse(422, {
          'message': taken,
          'errors': {
            'email': [taken],
          },
        }),
      );
      await pumpApp(tester);
      await tap(tester, tab('Comptes'));

      await tap(tester, find.text('Neema Kahindo'));
      await tap(tester, find.text('Enregistrer'));

      expect(server.requestsTo('PATCH', '/users/2').single.data, {
        'name': 'Neema Kahindo',
        'email': 'neema@furaha.test',
        'role': 'caissier',
        'actif': false,
      });
      expect(find.text(taken), findsOneWidget);
    });
  });
}
