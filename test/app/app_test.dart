import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/app.dart';
import 'package:furaha_restaurant/core/config/app_config.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/core/riverpod_retry.dart';
import 'package:furaha_restaurant/features/tables/presentation/tables_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';

// Parcours complets dans l'app entière : démarrage, connexion, redirection
// selon le rôle, choix du thème et déconnexion.
void main() {
  late FakeServer server;
  late FakeTokenStorage storage;
  late FakeThemeModeStore themeStore;

  setUp(() {
    server = FakeServer();
    storage = FakeTokenStorage();
    themeStore = FakeThemeModeStore();
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    AppConfig config = testConfig,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: noAutomaticRetry,
        overrides: testOverrides(
          server: server,
          storage: storage,
          themeStore: themeStore,
          config: config,
        ),
        child: const FurahaApp(),
      ),
    );
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text);
    await tester.ensureVisible(target);
    await tester.tap(target);
  }

  testWidgets('sans session : l’app ouvre l’écran de connexion', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.pumpAndSettle();

    expect(find.text('Se connecter'), findsOneWidget);
    expect(server.requests, isEmpty);
  });

  testWidgets('connexion puis déconnexion', (tester) async {
    server
      ..on('POST', '/login', FakeResponse(200, loginJson()))
      ..on('POST', '/logout', const FakeResponse(204))
      ..on(
        'GET',
        '/tables',
        FakeResponse(200, {
          'data': [tableJson()],
        }),
      );
    await pumpApp(tester);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Adresse e-mail'),
      'amani@furaha.test',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mot de passe'),
      'mot-de-passe-test',
    );
    await tapText(tester, 'Se connecter');
    await tester.pumpAndSettle();

    // Le serveur arrive sur le plan de salle.
    expect(find.text('Table 1'), findsOneWidget);
    expect(storage.session?.token, 'token-test');

    // Mon compte : son nom, puis la déconnexion.
    await tester.tap(find.byTooltip('Mon compte'));
    await tester.pumpAndSettle();
    expect(find.text('Amani Test'), findsOneWidget);
    await tapText(tester, 'Se déconnecter');
    await tester.pumpAndSettle();

    expect(find.text('Se connecter'), findsOneWidget);
    expect(storage.session, isNull);
    expect(server.requestsTo('POST', '/logout'), hasLength(1));
  });

  testWidgets('session enregistrée : ouverture directe de l’espace du rôle', (
    tester,
  ) async {
    storage.session = validSession;
    server
      ..on(
        'GET',
        '/me',
        FakeResponse(200, {'data': userJson(role: 'cuisinier')}),
      )
      ..on('GET', '/orders', FakeResponse(200, pageJson(const [])));
    await pumpApp(tester);
    await tester.pumpAndSettle();

    expect(find.text('File de la cuisine'), findsOneWidget);
  });

  testWidgets('serveur injoignable au démarrage : message, puis Réessayer', (
    tester,
  ) async {
    storage.session = validSession;
    server.on('GET', '/me', const FakeResponse.networkError());
    await pumpApp(tester);
    await tester.pumpAndSettle();

    expect(find.text(ApiException.networkMessage), findsOneWidget);

    server.on('GET', '/me', FakeResponse(200, {'data': userJson()}));
    server.on(
      'GET',
      '/tables',
      FakeResponse(200, {
        'data': [tableJson()],
      }),
    );
    await tapText(tester, 'Réessayer');
    await tester.pumpAndSettle();

    // Le serveur arrive sur le plan de salle.
    expect(find.text('Table 1'), findsOneWidget);
  });

  testWidgets('configuration absente : écran explicatif, aucun appel', (
    tester,
  ) async {
    await pumpApp(tester, config: const AppConfig(apiBaseUrl: ''));
    await tester.pumpAndSettle();

    expect(find.text('• API_BASE_URL n’est pas renseignée.'), findsOneWidget);
    expect(server.requests, isEmpty);
  });

  testWidgets('thème : le choix Sombre est appliqué et mémorisé', (
    tester,
  ) async {
    storage.session = validSession;
    server
      ..on('GET', '/me', FakeResponse(200, {'data': userJson()}))
      ..on(
        'GET',
        '/tables',
        FakeResponse(200, {
          'data': [tableJson()],
        }),
      );
    await pumpApp(tester);
    await tester.pumpAndSettle();

    Brightness currentBrightness() =>
        Theme.of(tester.element(find.byType(TablesScreen))).brightness;

    // Par défaut, l'app suit le téléphone (clair dans les tests).
    expect(currentBrightness(), Brightness.light);

    await tester.tap(find.byTooltip('Mon compte'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Sombre');
    await tester.pumpAndSettle();

    expect(currentBrightness(), Brightness.dark);
    expect(themeStore.saved, ThemeMode.dark);
  });
}
