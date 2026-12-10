import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/shells/admin_shell.dart';
import 'package:furaha_restaurant/app/shells/caisse_shell.dart';
import 'package:furaha_restaurant/app/shells/serveur_shell.dart';
import 'package:furaha_restaurant/app/shells/space_shell.dart';
import 'package:furaha_restaurant/app/widgets/pdf_viewer_screen.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/features/admin/data/stats_repository.dart';
import 'package:furaha_restaurant/features/admin/presentation/categories_screen.dart';
import 'package:furaha_restaurant/features/admin/presentation/dashboard_screen.dart';
import 'package:furaha_restaurant/features/admin/presentation/staff_screen.dart';
import 'package:furaha_restaurant/features/admin/presentation/tables_admin_screen.dart';
import 'package:furaha_restaurant/features/affichage/presentation/default_displays_screen.dart';
import 'package:furaha_restaurant/features/appels/presentation/service_calls_screen.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/auth/presentation/login_screen.dart';
import 'package:furaha_restaurant/features/auth/presentation/splash_screen.dart';
import 'package:furaha_restaurant/features/caisse/data/caisse_repository.dart';
import 'package:furaha_restaurant/features/caisse/presentation/cash_journal_screen.dart';
import 'package:furaha_restaurant/features/caisse/presentation/payment_screen.dart';
import 'package:furaha_restaurant/features/commandes/presentation/order_detail_screen.dart';
import 'package:furaha_restaurant/features/commandes/presentation/order_editor_screen.dart';
import 'package:furaha_restaurant/features/commandes/presentation/orders_screen.dart';
import 'package:furaha_restaurant/features/cuisine/presentation/kitchen_queue_screen.dart';
import 'package:furaha_restaurant/features/cuisine/presentation/menu_availability_screen.dart';
import 'package:furaha_restaurant/features/reservations/presentation/reservations_screen.dart';
import 'package:furaha_restaurant/features/tables/presentation/qr_cards/qr_cards_providers.dart';
import 'package:furaha_restaurant/features/tables/presentation/qr_cards/qr_cards_widgets.dart';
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
      // L'accueil de la cuisine est sa file de commandes.
      GoRoute(
        path: AppRoutes.cuisine,
        redirect: (_, _) => AppRoutes.orders(UserRole.cuisinier),
      ),
      _kitchenSpace(rootKey),
      // L'accueil de la caisse est la liste des commandes à encaisser.
      GoRoute(
        path: AppRoutes.caisse,
        redirect: (_, _) => AppRoutes.orders(UserRole.caissier),
      ),
      _cashierSpace(rootKey),
      // L'accueil de l'administration est son tableau de bord.
      GoRoute(
        path: AppRoutes.admin,
        redirect: (_, _) => AppRoutes.dashboard(UserRole.admin),
      ),
      _adminSpace(rootKey),
      // Les appels de l'administration : en plein écran, par-dessus les
      // onglets (ouverts depuis le bilan ou une notification).
      GoRoute(
        path: AppRoutes.calls(UserRole.admin),
        builder: (_, _) => const ServiceCallsScreen(),
      ),
      // Les présentations par défaut : en plein écran, ouvertes depuis le
      // volet « Mon compte » de l'administration.
      GoRoute(
        path: AppRoutes.displayDefaults(UserRole.admin),
        builder: (_, _) => const DefaultDisplaysScreen(),
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    session.dispose();
  });
  return router;
});

/// L'espace Service en salle : quatre onglets (Tables, Commandes, Appels,
/// Réservations).
/// La prise de commande et le détail s'ouvrent par-dessus, sans les onglets.
RouteBase _serviceSpace(GlobalKey<NavigatorState> rootKey) {
  const role = UserRole.serveur;
  return StatefulShellRoute.indexedStack(
    builder: (context, state, navigationShell) =>
        ServeurShell(navigationShell: navigationShell),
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
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.calls(role),
            builder: (_, _) => const ServiceCallsScreen(),
          ),
        ],
      ),
      StatefulShellBranch(routes: [reservationsRoute(role)]),
    ],
  );
}

/// L'espace Cuisine : la file des commandes et la disponibilité des plats.
RouteBase _kitchenSpace(GlobalKey<NavigatorState> rootKey) {
  const role = UserRole.cuisinier;
  return StatefulShellRoute.indexedStack(
    builder: (context, state, navigationShell) => SpaceShell(
      navigationShell: navigationShell,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.soup_kitchen_outlined),
          selectedIcon: Icon(Icons.soup_kitchen),
          label: 'File',
        ),
        NavigationDestination(
          icon: Icon(Icons.restaurant_menu_outlined),
          selectedIcon: Icon(Icons.restaurant_menu),
          label: 'Menu',
        ),
      ],
    ),
    branches: [
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.orders(role),
            builder: (_, _) => const KitchenQueueScreen(),
            routes: [orderDetailRoute(rootKey, role)],
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.menu(role),
            builder: (_, _) => const MenuAvailabilityScreen(),
          ),
        ],
      ),
    ],
  );
}

/// L'espace Caisse : commandes à encaisser, appels, journal de caisse.
RouteBase _cashierSpace(GlobalKey<NavigatorState> rootKey) {
  const role = UserRole.caissier;
  return StatefulShellRoute.indexedStack(
    builder: (context, state, navigationShell) =>
        CaisseShell(navigationShell: navigationShell),
    branches: [
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.orders(role),
            builder: (_, _) => const OrdersScreen(
              title: 'Caisse',
              filters: OrdersFilter.forCaisse,
            ),
            routes: [orderDetailRoute(rootKey, role)],
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.calls(role),
            builder: (_, _) => const ServiceCallsScreen(),
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.journal(role),
            builder: (_, _) => const CashJournalScreen(),
            routes: [cashReportRoute(rootKey)],
          ),
        ],
      ),
    ],
  );
}

/// L'espace Administration : bilan, commandes, réservations, menu, tables,
/// comptes.
RouteBase _adminSpace(GlobalKey<NavigatorState> rootKey) {
  const role = UserRole.admin;
  return StatefulShellRoute.indexedStack(
    builder: (context, state, navigationShell) =>
        AdminShell(navigationShell: navigationShell),
    branches: [
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.dashboard(role),
            builder: (_, _) => const DashboardScreen(),
            routes: [
              // « rapport?date=2026-12-03 » : le rapport du jour en PDF.
              GoRoute(
                path: 'rapport',
                parentNavigatorKey: rootKey,
                builder: (_, state) {
                  final date =
                      state.uri.queryParameters['date'] ??
                      apiDate(DateTime.now());
                  return PdfViewerScreen(
                    title: 'Rapport du jour',
                    filename: 'rapport-du-jour-$date.pdf',
                    document: dailyReportProvider(date),
                  );
                },
              ),
            ],
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.orders(role),
            builder: (_, _) => const OrdersScreen(title: 'Commandes'),
            routes: [orderDetailRoute(rootKey, role)],
          ),
        ],
      ),
      StatefulShellBranch(routes: [reservationsRoute(role)]),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.menu(role),
            builder: (_, _) => const MenuAvailabilityScreen(editable: true),
            routes: [
              GoRoute(
                path: 'categories',
                builder: (_, _) => const CategoriesScreen(),
              ),
            ],
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.tables(role),
            builder: (_, _) => const TablesAdminScreen(),
            routes: [
              // Les cartes QR, fabriquées dans l'app (deux par feuille
              // A4), avec le Wi-Fi des clients et l'avertissement si les
              // liens ne s'ouvriront pas chez les clients.
              GoRoute(
                path: 'qr-codes',
                parentNavigatorKey: rootKey,
                builder: (_, _) => PdfViewerScreen(
                  title: 'Cartes QR des tables',
                  filename: 'cartes-qr-tables.pdf',
                  document: qrCardsProvider,
                  actions: const [GuestWifiButton()],
                  notice: const QrLinkNotice(),
                ),
              ),
              // « carte-qr/12?numero=3 » : la carte d'une seule table.
              GoRoute(
                path: 'carte-qr/:tableId',
                parentNavigatorKey: rootKey,
                builder: (_, state) {
                  final id = int.parse(state.pathParameters['tableId']!);
                  final numero = state.uri.queryParameters['numero'] ?? '$id';
                  return PdfViewerScreen(
                    title: 'Carte QR de la table $numero',
                    filename: 'carte-qr-table-$numero.pdf',
                    document: tableQrCardProvider(id),
                    actions: const [GuestWifiButton()],
                    notice: QrLinkNotice(tableId: id),
                  );
                },
              ),
            ],
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.staff(role),
            builder: (_, _) => const StaffScreen(),
          ),
        ],
      ),
    ],
  );
}

/// L'onglet des réservations ; « reservations?filtre=a-confirmer » ouvre
/// directement les demandes à confirmer (bouton « Voir » des
/// notifications, raccourci du bilan).
GoRoute reservationsRoute(UserRole role) => GoRoute(
  path: Uri.parse(AppRoutes.reservations(role)).path,
  builder: (_, state) => ReservationsScreen(
    showPending:
        state.uri.queryParameters['filtre'] ==
        AppRoutes.pendingReservationsFilter,
  ),
);

/// « rapport?du=2026-12-01&au=2026-12-03 » : le rapport de caisse en PDF.
GoRoute cashReportRoute(GlobalKey<NavigatorState> rootKey) => GoRoute(
  path: 'rapport',
  parentNavigatorKey: rootKey,
  builder: (_, state) {
    final today = apiDate(DateTime.now());
    final from = state.uri.queryParameters['du'] ?? today;
    final to = state.uri.queryParameters['au'] ?? from;
    return PdfViewerScreen(
      title: 'Rapport de caisse',
      filename: 'rapport-caisse-$from-$to.pdf',
      document: cashReportProvider((from, to)),
    );
  },
);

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
        GoRoute(
          path: 'encaisser',
          parentNavigatorKey: rootKey,
          builder: (_, state) => PaymentScreen(orderId: _orderId(state)!),
        ),
        GoRoute(
          path: 'recu',
          parentNavigatorKey: rootKey,
          builder: (_, state) {
            final id = _orderId(state)!;
            return PdfViewerScreen(
              title: 'Ticket de caisse',
              subtitle: 'Commande n°$nbsp$id',
              filename: 'ticket-commande-$id.pdf',
              document: receiptProvider(id),
            );
          },
        ),
        GoRoute(
          path: 'facture',
          parentNavigatorKey: rootKey,
          builder: (_, state) {
            final id = _orderId(state)!;
            return PdfViewerScreen(
              title: 'Facture',
              subtitle: 'Commande n°$nbsp$id',
              filename: 'facture-commande-$id.pdf',
              document: invoiceProvider(id),
            );
          },
        ),
      ],
    );

int? _orderId(GoRouterState state) =>
    int.tryParse(state.pathParameters['id'] ?? '');
