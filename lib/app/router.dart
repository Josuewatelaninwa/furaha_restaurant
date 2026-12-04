import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/widgets/role_home_placeholder.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/auth/presentation/login_screen.dart';
import 'package:furaha_restaurant/features/auth/presentation/splash_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Les adresses des écrans de l'app.
abstract final class AppRoutes {
  static const splash = '/demarrage';
  static const login = '/connexion';
  static const serveur = '/serveur';
  static const cuisine = '/cuisine';
  static const caisse = '/caisse';
  static const admin = '/admin';

  /// L'espace d'accueil de chaque rôle.
  static String homeFor(UserRole role) => switch (role) {
    UserRole.admin => admin,
    UserRole.serveur => serveur,
    UserRole.cuisinier => cuisine,
    UserRole.caissier => caisse,
  };
}

/// Décide où envoyer l'utilisateur, selon l'état de la session et l'adresse
/// demandée. Renvoie `null` pour rester sur place.
///
/// C'est une fonction « pure » (ni réseau ni écran) : les tests la vérifient
/// facilement. Règles :
/// - session en cours de vérification, ou serveur injoignable → démarrage ;
/// - personne de connecté → connexion ;
/// - connecté → uniquement son propre espace (un serveur ne peut pas ouvrir
///   /caisse, même en tapant l'adresse).
String? redirectFor(AuthState auth, String location) {
  switch (auth) {
    case AuthChecking() || AuthStartupError():
      return location == AppRoutes.splash ? null : AppRoutes.splash;
    case AuthUnauthenticated():
      return location == AppRoutes.login ? null : AppRoutes.login;
    case AuthAuthenticated(:final user):
      final home = AppRoutes.homeFor(user.role);
      final insideHome = location == home || location.startsWith('$home/');
      return insideHome ? null : home;
  }
}

/// Le routeur de l'app (go_router).
///
/// Il se réévalue à chaque changement de session : se connecter ouvre
/// l'espace du rôle, se déconnecter (ou voir sa session expirer) ramène à la
/// connexion, sans que les écrans aient à naviguer eux-mêmes.
final routerProvider = Provider<GoRouter>((ref) {
  // go_router écoute un `Listenable` : on y recopie l'état de la session.
  final session = ValueNotifier<AuthState>(ref.read(authControllerProvider));
  ref.listen(authControllerProvider, (_, next) => session.value = next);

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: session,
    redirect: (context, state) =>
        redirectFor(session.value, state.matchedLocation),
    routes: [
      GoRoute(path: '/', redirect: (_, _) => AppRoutes.splash),
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
      for (final role in UserRole.values)
        GoRoute(
          path: AppRoutes.homeFor(role),
          builder: (_, _) => RoleHomePlaceholder(role: role),
        ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    session.dispose();
  });
  return router;
});
