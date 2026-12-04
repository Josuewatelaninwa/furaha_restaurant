import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/theme/app_theme.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/presentation/login_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';

void main() {
  late FakeServer server;
  late FakeTokenStorage storage;

  setUp(() {
    server = FakeServer();
    storage = FakeTokenStorage();
  });

  Future<void> pumpLoginScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: testOverrides(server: server, storage: storage),
        child: MaterialApp(theme: AppTheme.light, home: const LoginScreen()),
      ),
    );
  }

  final emailField = find.widgetWithText(TextFormField, 'Adresse e-mail');
  final passwordField = find.widgetWithText(TextFormField, 'Mot de passe');
  final submitButton = find.widgetWithText(FilledButton, 'Se connecter');

  Future<void> fillAndSubmit(
    WidgetTester tester, {
    String email = 'amani@furaha.test',
    String password = 'mot-de-passe-test',
  }) async {
    await tester.enterText(emailField, email);
    await tester.enterText(passwordField, password);
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
  }

  testWidgets('champs vides : messages de validation, aucun envoi', (
    tester,
  ) async {
    await pumpLoginScreen(tester);
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pump();

    expect(find.text('L’adresse e-mail est obligatoire.'), findsOneWidget);
    expect(find.text('Le mot de passe est obligatoire.'), findsOneWidget);
    expect(server.requests, isEmpty);
  });

  testWidgets('adresse e-mail mal écrite : message de validation', (
    tester,
  ) async {
    await pumpLoginScreen(tester);
    await fillAndSubmit(tester, email: 'pas-une-adresse');
    await tester.pump();

    expect(find.text('L’adresse e-mail doit être valide.'), findsOneWidget);
    expect(server.requests, isEmpty);
  });

  testWidgets('identifiants invalides : message du serveur, tel quel', (
    tester,
  ) async {
    server.on(
      'POST',
      '/login',
      const FakeResponse(401, {'message': 'Identifiants invalides.'}),
    );
    await pumpLoginScreen(tester);
    await fillAndSubmit(tester);
    await tester.pumpAndSettle();

    expect(find.text('Identifiants invalides.'), findsOneWidget);
  });

  testWidgets('erreur 422 : messages sous les champs, effacés à la saisie', (
    tester,
  ) async {
    server.on(
      'POST',
      '/login',
      const FakeResponse(422, {
        'message': 'Adresse refusée par le serveur. (and 1 more error)',
        'errors': {
          'email': ['Adresse refusée par le serveur.'],
          'password': ['Mot de passe refusé par le serveur.'],
        },
      }),
    );
    await pumpLoginScreen(tester);
    await fillAndSubmit(tester);
    await tester.pumpAndSettle();

    expect(find.text('Adresse refusée par le serveur.'), findsOneWidget);
    expect(find.text('Mot de passe refusé par le serveur.'), findsOneWidget);
    // Le message général de Laravel (en anglais) n'est pas affiché.
    expect(find.textContaining('more error'), findsNothing);

    await tester.enterText(emailField, 'autre@furaha.test');
    await tester.pump();
    expect(find.text('Adresse refusée par le serveur.'), findsNothing);
    expect(find.text('Mot de passe refusé par le serveur.'), findsOneWidget);
  });

  testWidgets('pendant l’envoi : bouton désactivé, un seul envoi', (
    tester,
  ) async {
    server.on(
      'POST',
      '/login',
      const FakeResponse(401, {
        'message': 'Identifiants invalides.',
      }, Duration(seconds: 2)),
    );
    await pumpLoginScreen(tester);
    await fillAndSubmit(tester);
    await tester.pump();

    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    expect(find.bySemanticsLabel('Connexion en cours'), findsOneWidget);

    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(server.requestsTo('POST', '/login'), hasLength(1));
    expect(find.text('Identifiants invalides.'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('session expirée : le message s’affiche sur la connexion', (
    tester,
  ) async {
    storage.session = expiredSession;
    await pumpLoginScreen(tester);
    await tester
        .container()
        .read(authControllerProvider.notifier)
        .restoreSession();
    await tester.pump();

    expect(find.text(AuthController.sessionExpiredMessage), findsOneWidget);
  });
}
