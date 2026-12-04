import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/app.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/riverpod_retry.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/data/display_preferences_store.dart';
import 'package:furaha_restaurant/features/affichage/presentation/layouts.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/menu/presentation/widgets/dish_views.dart';
import 'package:furaha_restaurant/features/tables/presentation/tables_screen.dart';
import 'package:furaha_restaurant/features/tables/presentation/widgets/table_plan.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';

// Les présentations personnalisables : chaque liste propose ses
// présentations, le choix est retenu pour chaque compte (même après une
// déconnexion), l'administration fixe celles proposées à chaque rôle, et
// changer de présentation ne change ni les données ni les actions.
void main() {
  group('règles', () {
    test('chaque liste ne propose que ses présentations', () {
      expect(DisplayModule.menuItems.modes, [
        DisplayMode.grid,
        DisplayMode.cards,
        DisplayMode.list,
      ]);
      expect(DisplayModule.categories.modes, DisplayModule.menuItems.modes);
      expect(DisplayModule.tables.modes, [
        DisplayMode.plan,
        DisplayMode.cards,
        DisplayMode.list,
      ]);
      expect(DisplayModule.orders.modes, [
        DisplayMode.kanban,
        DisplayMode.cards,
        DisplayMode.list,
      ]);
      expect(DisplayModule.staff.modes, [
        DisplayMode.cards,
        DisplayMode.table,
        DisplayMode.list,
      ]);
      expect(DisplayModule.payments.modes, DisplayModule.staff.modes);
      expect(DisplayModule.history.modes, [
        DisplayMode.timeline,
        DisplayMode.table,
      ]);
      // La présentation d'origine fait toujours partie des choix.
      for (final module in DisplayModule.values) {
        for (final role in UserRole.values) {
          expect(module.modes, contains(module.originalFor(role)));
        }
      }
    });

    test(
      'choix personnel, puis défaut du rôle, puis présentation d’origine',
      () {
        const neema = User(
          id: 7,
          name: 'Neema',
          email: 'neema@furaha.test',
          role: UserRole.serveur,
          actif: true,
        );
        const baraka = User(
          id: 8,
          name: 'Baraka',
          email: 'baraka@furaha.test',
          role: UserRole.serveur,
          actif: true,
        );
        var preferences = const DisplayPreferences();
        expect(
          preferences.resolve(neema, DisplayModule.tables),
          DisplayMode.cards,
        );

        preferences = preferences.withRoleDefault(
          UserRole.serveur,
          DisplayModule.tables,
          DisplayMode.plan,
        );
        expect(
          preferences.resolve(neema, DisplayModule.tables),
          DisplayMode.plan,
        );

        preferences = preferences.withUserChoice(
          7,
          DisplayModule.tables,
          DisplayMode.list,
        );
        expect(
          preferences.resolve(neema, DisplayModule.tables),
          DisplayMode.list,
        );
        // Le choix de Neema ne change rien pour Baraka.
        expect(
          preferences.resolve(baraka, DisplayModule.tables),
          DisplayMode.plan,
        );
        // Le défaut des serveurs ne concerne pas la cuisine.
        expect(
          preferences.roleDefault(UserRole.cuisinier, DisplayModule.orders),
          DisplayMode.kanban,
        );
        expect(preferences.hasChoices(7), isTrue);
        expect(preferences.hasChoices(8), isFalse);
      },
    );

    test('relecture de l’appareil : les valeurs illisibles sont ignorées', () {
      final preferences = SharedPreferencesDisplayStore.parse({
        'affichage.compte.7.tables': 'plan',
        // Le kanban n'est pas proposé pour les plats.
        'affichage.compte.7.plats': 'kanban',
        'affichage.compte.x.tables': 'list',
        'affichage.compte.7.commandes': 42,
        'affichage.role.serveur.plats': 'grid',
        'affichage.role.inconnu.plats': 'grid',
        'affichage.role.serveur.inconnue': 'grid',
        'autre.compte.7.tables': 'list',
      });
      expect(preferences.byUser, {(7, DisplayModule.tables): DisplayMode.plan});
      expect(preferences.byRole, {
        (UserRole.serveur, DisplayModule.menuItems): DisplayMode.grid,
      });
      expect(
        SharedPreferencesDisplayStore.userKey(7, DisplayModule.tables),
        'affichage.compte.7.tables',
      );
      expect(
        SharedPreferencesDisplayStore.roleKey(
          UserRole.caissier,
          DisplayModule.payments,
        ),
        'affichage.role.caissier.paiements',
      );
    });
  });

  group('dans l’app', () {
    late FakeServer server;
    late FakeTokenStorage storage;

    setUp(() {
      storage = FakeTokenStorage(validSession);
      server = FakeServer()
        ..on('GET', '/me', FakeResponse(200, {'data': userJson()}))
        ..on('POST', '/logout', const FakeResponse(204))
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
            'data': [categoryJson()],
          }),
        )
        ..on(
          'GET',
          '/menu-items',
          FakeResponse(
            200,
            pageJson([
              menuItemJson(),
              menuItemJson(id: 2, nom: 'Poisson grillé', prix: 15),
            ]),
          ),
        )
        ..on(
          'GET',
          '/orders',
          FakeResponse(
            200,
            pageJson([
              orderJson(),
              orderJson(id: 11, statut: 'prete', tableId: 2, tableNumero: 2),
            ]),
          ),
        )
        ..on('GET', '/service-calls', FakeResponse(200, pageJson(const [])));
    });

    Future<void> pumpApp(
      WidgetTester tester, {
      FakeDisplayStore? store,
      double width = 800,
    }) async {
      tester.view.physicalSize = Size(width, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: noAutomaticRetry,
          overrides: testOverrides(
            server: server,
            storage: storage,
            displayStore: store,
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

    Future<void> choose(
      WidgetTester tester,
      String tooltip,
      String mode,
    ) async {
      await tap(tester, find.byTooltip(tooltip));
      await tap(tester, find.text(mode).last);
    }

    Finder tab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

    Future<void> login(WidgetTester tester, Map<String, dynamic> user) async {
      server.on(
        'POST',
        '/login',
        FakeResponse(200, {
          'token': 'token-${user['id']}',
          'expires_at': '2026-12-03T21:00:00+00:00',
          'user': user,
        }),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Adresse e-mail'),
        '${user['email']}',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Mot de passe'),
        'mot-de-passe-test',
      );
      await tap(tester, find.text('Se connecter'));
    }

    Future<void> logout(WidgetTester tester) async {
      await tap(tester, find.byTooltip('Mon compte'));
      await tap(tester, find.text('Se déconnecter'));
    }

    testWidgets('le serveur passe ses tables en plan : mêmes tables, même '
        'action, choix retenu', (tester) async {
      final store = FakeDisplayStore();
      await pumpApp(tester, store: store);
      // D'origine, le serveur voit ses tables en cartes.
      expect(find.byType(TableCard), findsNWidgets(2));

      // Le sélecteur ne propose que les présentations des tables.
      await tap(tester, find.byTooltip('Présentation des tables'));
      expect(find.text('Plan'), findsOneWidget);
      expect(find.text('Cartes'), findsOneWidget);
      expect(find.text('Liste'), findsOneWidget);
      expect(find.text('Kanban'), findsNothing);
      await tap(tester, find.text('Plan'));

      expect(find.byType(TablePlan), findsOneWidget);
      expect(find.byType(TableCard), findsNothing);
      expect(store.saved.byUser, {(1, DisplayModule.tables): DisplayMode.plan});

      // Toucher une table du plan ouvre la prise de commande, comme avant.
      await tap(
        tester,
        find.descendant(of: find.byType(TablePlan), matching: find.text('1')),
      );
      expect(find.text('Panier (0)'), findsOneWidget);
    });

    testWidgets('les choix restent après une déconnexion, et chacun garde '
        'les siens', (tester) async {
      storage.session = null;
      await pumpApp(tester);
      final amani = userJson();
      final neema = userJson(id: 2, name: 'Neema', email: 'neema@furaha.test');

      await login(tester, amani);
      await choose(tester, 'Présentation des tables', 'Liste');
      expect(find.byType(TableListTile), findsNWidgets(2));
      await logout(tester);

      // Neema, sur le même téléphone, garde la présentation d'origine.
      await login(tester, neema);
      expect(find.byType(TableCard), findsNWidgets(2));
      await logout(tester);

      // Amani retrouve sa liste.
      await login(tester, amani);
      expect(find.byType(TableListTile), findsNWidgets(2));
    });

    testWidgets('au lancement, l’app reprend les présentations enregistrées', (
      tester,
    ) async {
      await pumpApp(
        tester,
        // Assez large pour voir les quatre colonnes côte à côte.
        width: 1400,
        store: FakeDisplayStore(
          const DisplayPreferences(
            byUser: {(1, DisplayModule.orders): DisplayMode.kanban},
          ),
        ),
      );
      await tap(tester, tab('Commandes'));

      // Une colonne par statut du filtre « En cours », avec son nombre.
      expect(find.byType(KanbanBoard), findsOneWidget);
      expect(find.text('En attente (1)'), findsOneWidget);
      expect(find.text('Prête (1)'), findsOneWidget);
      expect(find.text('À valider (0)'), findsOneWidget);
    });

    testWidgets('la présentation par défaut du rôle s’applique, le choix '
        'personnel l’emporte', (tester) async {
      await pumpApp(
        tester,
        store: FakeDisplayStore(
          const DisplayPreferences(
            byRole: {
              (UserRole.serveur, DisplayModule.tables): DisplayMode.plan,
              (UserRole.serveur, DisplayModule.orders): DisplayMode.list,
            },
            byUser: {(1, DisplayModule.orders): DisplayMode.cards},
          ),
        ),
      );
      expect(find.byType(TablePlan), findsOneWidget);

      await tap(tester, tab('Commandes'));
      expect(find.byType(KanbanBoard), findsNothing);
      expect(find.text('Table 2'), findsOneWidget);
    });

    testWidgets('l’administration règle les présentations de chaque espace', (
      tester,
    ) async {
      server.on(
        'GET',
        '/me',
        FakeResponse(200, {'data': userJson(role: 'admin')}),
      );
      final store = FakeDisplayStore();
      await pumpApp(tester, store: store);

      await tap(tester, find.byTooltip('Mon compte'));
      await tap(tester, find.text('Présentations par défaut de l’équipe'));
      expect(find.text('Présentations par défaut'), findsOneWidget);

      // Première ligne : les tables de l'espace Service en salle.
      await tap(
        tester,
        find.descendant(
          of: find.byType(SegmentedButton<DisplayMode>).first,
          matching: find.text('Plan'),
        ),
      );
      expect(store.saved.byRole, {
        (UserRole.serveur, DisplayModule.tables): DisplayMode.plan,
      });
      // Les choix personnels ne bougent pas.
      expect(store.saved.byUser, isEmpty);

      // Le bouton est en bas de la page : on la fait défiler.
      final reset = find.text('Rétablir les présentations d’origine');
      await tester.dragUntilVisible(
        reset,
        find.byType(ListView),
        const Offset(0, -400),
      );
      await tap(tester, reset);
      expect(store.saved.byRole, isEmpty);
    });

    testWidgets('cuisine : en grille, l’interrupteur de disponibilité '
        'fonctionne comme en liste', (tester) async {
      server
        ..on(
          'GET',
          '/me',
          FakeResponse(200, {'data': userJson(role: 'cuisinier')}),
        )
        ..on(
          'PATCH',
          '/menu-items/1/availability',
          FakeResponse(200, {'data': menuItemJson(disponible: false)}),
        );
      await pumpApp(
        tester,
        store: FakeDisplayStore(
          const DisplayPreferences(
            byUser: {(1, DisplayModule.menuItems): DisplayMode.grid},
          ),
        ),
      );
      await tap(tester, tab('Menu'));

      expect(find.byType(DishGridTile), findsNWidgets(2));
      await tap(tester, find.byType(Switch).first);

      expect(
        server.requestsTo('PATCH', '/menu-items/1/availability').single.data,
        {'disponible': false},
      );
      expect(find.text('Épuisé'), findsOneWidget);
    });

    testWidgets('administration : les comptes en tableau, toucher une ligne '
        'ouvre le formulaire', (tester) async {
      server
        ..on('GET', '/me', FakeResponse(200, {'data': userJson(role: 'admin')}))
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
      await pumpApp(
        tester,
        store: FakeDisplayStore(
          const DisplayPreferences(
            byUser: {(1, DisplayModule.staff): DisplayMode.table},
          ),
        ),
      );
      await tap(tester, tab('Comptes'));

      expect(find.byType(DataTable), findsOneWidget);
      expect(find.text('Amani Test (vous)'), findsOneWidget);
      expect(find.text('Désactivé'), findsOneWidget);
      await tap(tester, find.text('Neema Kahindo'));
      expect(find.text('Modifier le compte'), findsOneWidget);
    });

    testWidgets('détail d’une commande : historique en tableau et paiements '
        'en cartes', (tester) async {
      final paid = orderJson(statut: 'payee', total: 25, montantPaye: 25)
        ..['preparation_started_at'] = '2026-12-03T08:40:00.000000Z'
        ..['ready_at'] = '2026-12-03T08:52:00.000000Z'
        ..['served_at'] = '2026-12-03T08:55:00.000000Z'
        ..['payments'] = [paymentJson()];
      server
        ..on(
          'GET',
          '/me',
          FakeResponse(200, {'data': userJson(role: 'caissier')}),
        )
        ..on('GET', '/orders', FakeResponse(200, pageJson([paid])))
        ..on('GET', '/orders/10', FakeResponse(200, {'data': paid}));
      await pumpApp(
        tester,
        store: FakeDisplayStore(
          const DisplayPreferences(
            byUser: {
              (1, DisplayModule.history): DisplayMode.table,
              (1, DisplayModule.payments): DisplayMode.cards,
            },
          ),
        ),
      );
      await tap(tester, find.text('Table 1'));

      // L'historique : une ligne par étape, avec la durée de chacune.
      expect(find.text('Étape'), findsOneWidget);
      expect(find.text('Après l’étape précédente'), findsOneWidget);
      expect(find.text('Payée'), findsWidgets);
      expect(find.text('10 min'), findsOneWidget);
      expect(find.text('12 min'), findsOneWidget);
      // Le paiement, en carte : son mode et son caissier.
      expect(find.text('Espèces'), findsOneWidget);
      expect(find.textContaining('Bahati Caisse'), findsOneWidget);
    });

    testWidgets('journal de caisse : les paiements de la période, toucher '
        'un paiement ouvre sa commande', (tester) async {
      server
        ..on(
          'GET',
          '/me',
          FakeResponse(200, {'data': userJson(role: 'caissier')}),
        )
        ..on(
          'GET',
          '/payments/summary',
          const FakeResponse(200, {
            'data': {
              'date_from': '2026-12-03',
              'date_to': '2026-12-03',
              'total_encaisse': 25,
              'nombre_paiements': 1,
              'par_mode': <String, dynamic>{},
            },
          }),
        )
        ..on('GET', '/payments', FakeResponse(200, pageJson([paymentJson()])))
        ..on('GET', '/orders/10', FakeResponse(200, {'data': orderJson()}));
      await pumpApp(tester);
      await tap(tester, tab('Journal'));

      final request = server.requestsTo('GET', '/payments').single;
      expect(request.queryParameters['per_page'], 100);
      expect(
        request.queryParameters['date_from'],
        request.queryParameters['date_to'],
      );
      await tap(tester, find.textContaining('Commande n°'));
      expect(find.text('Commande n°${nbsp}10'), findsOneWidget);
    });
  });
}
