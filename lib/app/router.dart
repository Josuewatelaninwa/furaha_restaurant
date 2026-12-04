import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/shells/space_shell.dart';
import 'package:furaha_restaurant/app/widgets/role_home_placeholder.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/auth/presentation/login_screen.dart';
import 'package:furaha_restaurant/features/auth/presentation/splash_screen.dart';
import 'package:furaha_restaurant/features/commandes/presentation/order_detail_screen.dart';
import 'package:furaha_restaurant/features/commandes/presentation/order_editor_screen.dart';
import 'package:furaha_restaurant/features/commandes/presentation/orders_screen.dart';
import 'package:furaha_restaurant/features/tables/presentation/tables_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

export 'package:furaha_restaurant/app/routes.dart';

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

  // Le navigateur principal : les écrans de commande s'y ouvrent par-dessus
  // les onglets, en plein écran.
  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'racine');

  final router = GoRouter(
    navigatorKey: rootKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: session,
    redirect: (context, state) =>
        redirectFor(session.value, state.matchedLocation),
    routes: [
      GoRoute(path: '/', redirect: (_, _) => AppRoutes.splash),
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
      _serviceSpace(rootKey),
      // Espaces dont les écrans arrivent aux étapes suivantes.
      for (final role in [
        UserRole.cuisinier,
        UserRole.caissier,
        UserRole.admin,
      ])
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

/// L'espace Service en salle : deux onglets (Tables, Commandes). La prise
/// de commande et le détail s'ouvrent par-dessus, sans les onglets.
RouteBase _serviceSpace(GlobalKey<NavigatorState> rootKey) {
  const role = UserRole.serveur;
  return StatefulShellRoute.indexedStack(
    builder: (context, state, navigationShell) => SpaceShell(
      navigationShell: navigationShell,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.table_restaurant_outlined),
          selectedIcon: Icon(Icons.table_restaurant),
          label: 'Tables',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long),
          label: 'Commandes',
        ),
      ],
    ),
    branches: [
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.homeFor(role),
            builder: (_, _) => const TablesScreen(),
            routes: [newOrderRoute(rootKey, role)],
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.orders(role),
            builder: (_, _) => const OrdersScreen(),
            routes: [orderDetailRoute(rootKey, role)],
          ),
        ],
      ),
    ],
  );
}

/// « nouvelle-commande?table=3&numero=4 » ou « nouvelle-commande?emporter=1 ».
/// Des paramètres incomplets ramènent à l'accueil de l'espace.
GoRoute newOrderRoute(GlobalKey<NavigatorState> rootKey, UserRole role) =>
    GoRoute(
      path: 'nouvelle-commande',
      parentNavigatorKey: rootKey,
      redirect: (_, state) =>
          OrderEditorTarget.fromQuery(state.uri.queryParameters) == null
          ? AppRoutes.homeFor(role)
          : null,
      builder: (_, state) => OrderEditorScreen(
        target: OrderEditorTarget.fromQuery(state.uri.queryParameters)!,
      ),
    );

/// « :id » (détail d'une commande) et « :id/modifier ». Un numéro illisible
/// ramène à la liste des commandes.
GoRoute orderDetailRoute(GlobalKey<NavigatorState> rootKey, UserRole role) =>
    GoRoute(
      path: ':id',
      parentNavigatorKey: rootKey,
      redirect: (_, state) =>
          _orderId(state) == null ? AppRoutes.orders(role) : null,
      builder: (_, state) => OrderDetailScreen(orderId: _orderId(state)!),
      routes: [
        GoRoute(
          path: 'modifier',
          parentNavigatorKey: rootKey,
          builder: (_, state) =>
              OrderEditorScreen(target: EditOrderItems(_orderId(state)!)),
        ),
      ],
    );

int? _orderId(GoRouterState state) =>
    int.tryParse(state.pathParameters['id'] ?? '');
