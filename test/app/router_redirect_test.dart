import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/router.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';

void main() {
  AuthAuthenticated connected(UserRole role) => AuthAuthenticated(
    User(
      id: 1,
      name: 'Amani Test',
      email: 'amani@furaha.test',
      role: role,
      actif: true,
    ),
  );

  test('vérification de la session : écran de démarrage', () {
    const state = AuthChecking();
    expect(redirectFor(state, AppRoutes.login), AppRoutes.splash);
    expect(redirectFor(state, AppRoutes.serveur), AppRoutes.splash);
    expect(redirectFor(state, AppRoutes.splash), isNull);
  });

  test('serveur injoignable au démarrage : écran de démarrage', () {
    const state = AuthStartupError('Serveur injoignable');
    expect(redirectFor(state, AppRoutes.caisse), AppRoutes.splash);
    expect(redirectFor(state, AppRoutes.splash), isNull);
  });

  test('personne de connecté : écran de connexion', () {
    const state = AuthUnauthenticated();
    expect(redirectFor(state, AppRoutes.splash), AppRoutes.login);
    expect(redirectFor(state, AppRoutes.admin), AppRoutes.login);
    expect(redirectFor(state, AppRoutes.login), isNull);
  });

  test('chaque rôle arrive dans son espace', () {
    expect(
      redirectFor(connected(UserRole.admin), AppRoutes.login),
      AppRoutes.admin,
    );
    expect(
      redirectFor(connected(UserRole.serveur), AppRoutes.login),
      AppRoutes.serveur,
    );
    expect(
      redirectFor(connected(UserRole.cuisinier), AppRoutes.splash),
      AppRoutes.cuisine,
    );
    expect(
      redirectFor(connected(UserRole.caissier), AppRoutes.splash),
      AppRoutes.caisse,
    );
  });

  test('un rôle reste dans son espace et ses sous-pages', () {
    final serveur = connected(UserRole.serveur);
    expect(redirectFor(serveur, AppRoutes.serveur), isNull);
    expect(redirectFor(serveur, '${AppRoutes.serveur}/tables'), isNull);
  });

  test('un rôle ne peut pas ouvrir l’espace d’un autre', () {
    final serveur = connected(UserRole.serveur);
    expect(redirectFor(serveur, AppRoutes.caisse), AppRoutes.serveur);
    expect(redirectFor(serveur, AppRoutes.admin), AppRoutes.serveur);
    // Une adresse qui commence pareil n'est pas une sous-page.
    expect(redirectFor(serveur, '${AppRoutes.serveur}s'), AppRoutes.serveur);
    expect(
      redirectFor(connected(UserRole.cuisinier), AppRoutes.serveur),
      AppRoutes.cuisine,
    );
  });
} 
