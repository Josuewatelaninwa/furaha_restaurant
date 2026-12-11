import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/app.dart';
import 'package:furaha_restaurant/core/config/restaurant_settings.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/riverpod_retry.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/caisse/domain/payment.dart';
import 'package:furaha_restaurant/features/restaurant/application/restaurant_controller.dart';

import '../../helpers/fakes.dart';

// Les informations du restaurant (GET /restaurant) : chargées à la
// connexion, gardées en cache, utilisées partout (montants, heures, modes
// de paiement, volet « Mon compte »). Ordre de priorité : l'API, puis le
// cache, puis la configuration de l'app.
void main() {
  late FakeServer server;
  late FakeTokenStorage storage;
  late FakeRestaurantCache cache;

  setUp(() {
    server = FakeServer();
    storage = FakeTokenStorage();
    cache = FakeRestaurantCache();
  });

  // Les réglages actifs sont partagés par les fonctions de mise en forme :
  // chaque test repart des réglages de la configuration.
  tearDown(
    () => applyRestaurantSettings(const RestaurantSettings.fromEnvironment()),
  );

  ProviderContainer createContainer() => ProviderContainer.test(
    overrides: testOverrides(
      server: server,
      storage: storage,
      restaurantCache: cache,
    ),
  );

  Future<void> logIn(ProviderContainer container) => container
      .read(authControllerProvider.notifier)
      .login(email: 'amani@furaha.test', password: 'mot-de-passe-test');

  group('RestaurantSettings.fromApi', () {
    const config = RestaurantSettings();

    test('lit le nom, les coordonnées, la devise, le fuseau et les modes', () {
      final settings = RestaurantSettings.fromApi(
        restaurantJson(fuseauHoraire: 'Africa/Kinshasa'),
        fallback: config,
      );

      expect(settings.name, 'Furaha Lubumbashi');
      expect(settings.address, 'Avenue Kasaï 12, Lubumbashi');
      expect(settings.phone, '+243 990 000 000');
      expect(settings.currency, Currency.cdf);
      expect(settings.timeZone, RestaurantTimeZone.kinshasa);
      expect(settings.paymentModes, const [
        PaymentModeOption('especes', 'Cash'),
        PaymentModeOption('mobile_money', 'M-Pesa'),
      ]);
      // La seconde devise n'est pas (encore) donnée par l'API.
      expect(settings.otherCurrencyCode, config.otherCurrencyCode);
    });

    test('une valeur absente ou inconnue garde celle de secours', () {
      final settings = RestaurantSettings.fromApi({
        'nom': '  ',
        'devise': 'XXX', // Valeur par défaut du backend non configuré.
        'fuseau_horaire': 'Europe/Nulle-Part',
        'modes_paiement': [
          {'code': '', 'libelle': 'Vide'},
          'illisible',
        ],
      }, fallback: config);

      expect(settings, config);
    });
  });

  test('connexion : GET /restaurant, réglages appliqués partout et gardés '
      'en cache', () async {
    server
      ..on('POST', '/login', FakeResponse(200, loginJson(role: 'caissier')))
      ..on(
        'GET',
        '/restaurant',
        FakeResponse(200, {
          'data': restaurantJson(fuseauHoraire: 'Africa/Kinshasa'),
        }),
      );
    final container = createContainer();
    // Avant : la configuration de l'app (dollar, heure de Lubumbashi).
    expect(container.read(restaurantSettingsProvider).currency, Currency.usd);

    await logIn(container);

    expect(server.requestsTo('GET', '/restaurant'), hasLength(1));
    final settings = container.read(restaurantSettingsProvider);
    expect(settings.name, 'Furaha Lubumbashi');
    expect(settings.currency, Currency.cdf);
    // Les fonctions de mise en forme suivent : francs congolais, heure de
    // Kinshasa (UTC+1).
    expect(formatMoney(35000), '35${nbsp}000${nbsp}FC');
    expect(formatTime(DateTime.utc(2026, 12, 3, 9)), '10:00');
    // La caisse ne propose que les modes acceptés, avec leurs libellés.
    expect(PaymentMode.offered, [PaymentMode.especes, PaymentMode.mobileMoney]);
    expect(PaymentMode.mobileMoney.label, 'M-Pesa');
    // Gardé pour le prochain lancement.
    expect(cache.saved, restaurantJson(fuseauHoraire: 'Africa/Kinshasa'));
  });

  test('serveur injoignable : les réglages du cache restent', () async {
    storage.session = validSession;
    cache.saved = restaurantJson(nom: 'Furaha (cache)');
    server
      ..on('GET', '/me', FakeResponse(200, {'data': userJson()}))
      ..on('GET', '/restaurant', const FakeResponse.networkError());
    final container = createContainer();

    // Dès le lancement, avant toute requête : le cache.
    expect(container.read(restaurantSettingsProvider).name, 'Furaha (cache)');

    await container.read(authControllerProvider.notifier).restoreSession();

    expect(container.read(authControllerProvider), isA<AuthAuthenticated>());
    final settings = container.read(restaurantSettingsProvider);
    expect(settings.name, 'Furaha (cache)');
    expect(settings.currency, Currency.cdf);
    expect(formatMoney(2500), '2${nbsp}500${nbsp}FC');
    expect(cache.saved, restaurantJson(nom: 'Furaha (cache)'));
  });

  test('ni API ni cache : la configuration de l’app', () async {
    server.on('POST', '/login', FakeResponse(200, loginJson()));
    // GET /restaurant n'est pas préparé : le faux serveur répond 404.
    final container = createContainer();

    await logIn(container);

    expect(container.read(authControllerProvider), isA<AuthAuthenticated>());
    final settings = container.read(restaurantSettingsProvider);
    expect(settings, testConfig.restaurant);
    expect(settings.name, RestaurantSettings.defaultName);
    expect(formatMoney(12.5), '12,50$nbsp\$');
    expect(PaymentMode.offered, PaymentMode.values);
    expect(cache.saved, isNull);
  });

  testWidgets('« Mon compte » affiche les informations de l’API', (
    tester,
  ) async {
    storage.session = validSession;
    server
      ..on('GET', '/me', FakeResponse(200, {'data': userJson()}))
      ..on('GET', '/tables', FakeResponse(200, {'data': <Object>[]}))
      ..on('GET', '/restaurant', FakeResponse(200, {'data': restaurantJson()}));
    await tester.pumpWidget(
      ProviderScope(
        retry: noAutomaticRetry,
        overrides: testOverrides(
          server: server,
          storage: storage,
          restaurantCache: cache,
        ),
        child: const FurahaApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Mon compte'));
    await tester.pumpAndSettle();

    expect(find.text('Furaha Lubumbashi'), findsOneWidget);
    expect(find.text('Avenue Kasaï 12, Lubumbashi'), findsOneWidget);
    expect(find.text('+243 990 000 000'), findsOneWidget);
    expect(find.text('Prix en franc congolais (FC)'), findsOneWidget);
    expect(find.text('Paiements acceptés$nbsp: Cash, M-Pesa'), findsOneWidget);
  });
}
