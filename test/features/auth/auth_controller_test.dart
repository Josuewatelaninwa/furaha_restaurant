import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';

import '../../helpers/fakes.dart';

void main() {
  late FakeServer server;
  late FakeTokenStorage storage;

  setUp(() {
    server = FakeServer();
    storage = FakeTokenStorage();
  });

  /// Un conteneur Riverpod neuf, avec le faux serveur et le faux stockage.
  /// `ProviderContainer.test` le libère automatiquement à la fin du test.
  ProviderContainer createContainer() => ProviderContainer.test(
    overrides: testOverrides(server: server, storage: storage),
  );

  AuthController controllerOf(ProviderContainer container) =>
      container.read(authControllerProvider.notifier);

  /// Connecte un utilisateur au rôle donné.
  Future<ProviderContainer> loggedIn({String role = 'serveur'}) async {
    server.on('POST', '/login', FakeResponse(200, loginJson(role: role)));
    final container = createContainer();
    await controllerOf(container)
        .login(email: 'amani@furaha.test', password: 'mot-de-passe-test');
    return container;
  }

  group('au démarrage', () {
    test('sans session enregistrée : connexion, sans appel réseau', () async {
      final container = createContainer();
      await controllerOf(container).restoreSession();

      final state = container.read(authControllerProvider);
      expect(state, isA<AuthUnauthenticated>());
      expect((state as AuthUnauthenticated).message, isNull);
      expect(server.requests, isEmpty);
    });

    test('session expirée : effacée, sans appel réseau', () async {
      storage.session = expiredSession;
      final container = createContainer();
      await controllerOf(container).restoreSession();

      final state = container.read(authControllerProvider);
      expect(
        (state as AuthUnauthenticated).message,
        AuthController.sessionExpiredMessage,
      );
      expect(storage.session, isNull);
      expect(server.requests, isEmpty);
    });

    test(
      'session valable : GET /me avec le token, puis espace du rôle',
      () async {
        storage.session = validSession;
        server.on(
          'GET',
          '/me',
          FakeResponse(200, {'data': userJson(role: 'caissier')}),
        );
        final container = createContainer();
        await controllerOf(container).restoreSession();

        final state = container.read(authControllerProvider);
        expect((state as AuthAuthenticated).user.role, UserRole.caissier);
        expect(
          server.requestsTo('GET', '/me').single.headers['Authorization'],
          'Bearer token-enregistre',
        );
      },
    );

    test('token refusé (401) : effacé, retour à la connexion', () async {
      storage.session = validSession;
      server.on(
        'GET',
        '/me',
        const FakeResponse(401, {'message': 'Unauthenticated.'}),
      );
      final container = createContainer();
      await controllerOf(container).restoreSession();

      final state = container.read(authControllerProvider);
      expect(
        (state as AuthUnauthenticated).message,
        AuthController.sessionExpiredMessage,
      );
      expect(storage.session, isNull);
    });

    test('serveur injoignable : erreur affichée, token gardé', () async {
      storage.session = validSession;
      server.on('GET', '/me', const FakeResponse.networkError());
      final container = createContainer();
      await controllerOf(container).restoreSession();

      final state = container.read(authControllerProvider);
      expect((state as AuthStartupError).message, ApiException.networkMessage);
      expect(storage.session, isNotNull);
    });

    test('rôle inconnu : déconnexion avec un message clair', () async {
      storage.session = validSession;
      server.on(
        'GET',
        '/me',
        FakeResponse(200, {'data': userJson(role: 'livreur')}),
      );
      final container = createContainer();
      await controllerOf(container).restoreSession();

      final state = container.read(authControllerProvider);
      expect((state as AuthUnauthenticated).message, contains('« livreur »'));
      expect(storage.session, isNull);
    });
  });

  group('connexion', () {
    test('succès : session enregistrée, e-mail nettoyé', () async {
      server.on('POST', '/login', FakeResponse(200, loginJson(role: 'admin')));
      final container = createContainer();
      await controllerOf(container)
          .login(email: '  amani@furaha.test ', password: 'mot-de-passe-test');

      final state = container.read(authControllerProvider);
      expect((state as AuthAuthenticated).user.role, UserRole.admin);
      expect(storage.session?.token, 'token-test');
      expect(storage.session?.expiresAt, DateTime.utc(2026, 12, 3, 21));
      expect(server.requestsTo('POST', '/login').single.data, {
        'email': 'amani@furaha.test',
        'password': 'mot-de-passe-test',
      });
    });

    test(
      'identifiants invalides : message du serveur, aucune session',
      () async {
        server.on(
          'POST',
          '/login',
          const FakeResponse(401, {'message': 'Identifiants invalides.'}),
        );
        final container = createContainer();
        await controllerOf(container).restoreSession();

        await expectLater(
          controllerOf(container)
              .login(email: 'amani@furaha.test', password: 'mauvais'),
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              'Identifiants invalides.',
            ),
          ),
        );
        // Ce 401 ne doit pas être pris pour une session expirée : aucun token
        // n'avait été envoyé.
        final state = container.read(authControllerProvider);
        expect((state as AuthUnauthenticated).message, isNull);
        expect(storage.session, isNull);
      },
    );

    test(
      'stockage chiffré en panne : la connexion fonctionne quand même',
      () async {
        storage.failOnSave = true;
        final container = await loggedIn();

        expect(
          container.read(authControllerProvider),
          isA<AuthAuthenticated>(),
        );
        expect(storage.session, isNull);
      },
    );
  });

  test('un 401 sur une autre requête ramène à la connexion', () async {
    server.on(
      'GET',
      '/commandes',
      const FakeResponse(401, {'message': 'Unauthenticated.'}),
    );
    final container = await loggedIn();

    await expectLater(
      container.read(dioProvider).get<Object?>('/commandes'),
      throwsA(isA<DioException>()),
    );
    await Future<void>.delayed(Duration.zero);

    final state = container.read(authControllerProvider);
    expect(
      (state as AuthUnauthenticated).message,
      AuthController.sessionExpiredMessage,
    );
    expect(storage.session, isNull);
  });

  test('déconnexion hors ligne : la session est quand même effacée', () async {
    server.on('POST', '/logout', const FakeResponse.networkError());
    final container = await loggedIn();

    await controllerOf(container).logout();

    final state = container.read(authControllerProvider);
    expect((state as AuthUnauthenticated).message, isNull);
    expect(storage.session, isNull);
    expect(
      server.requestsTo('POST', '/logout').single.headers['Authorization'],
      'Bearer token-test',
    );
  });

  group('retour au premier plan', () {
    test('token révoqué : retour à la connexion', () async {
      final container = await loggedIn();
      server.on(
        'GET',
        '/me',
        const FakeResponse(401, {'message': 'Unauthenticated.'}),
      );

      await controllerOf(container).refreshSession();
      await Future<void>.delayed(Duration.zero);

      final state = container.read(authControllerProvider);
      expect(
        (state as AuthUnauthenticated).message,
        AuthController.sessionExpiredMessage,
      );
      expect(storage.session, isNull);
    });

    test('réseau coupé : la session est gardée', () async {
      final container = await loggedIn();
      server.on('GET', '/me', const FakeResponse.networkError());

      await controllerOf(container).refreshSession();

      expect(container.read(authControllerProvider), isA<AuthAuthenticated>());
      expect(storage.session, isNotNull);
    });
  });
}
