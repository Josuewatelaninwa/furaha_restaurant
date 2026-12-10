import 'package:furaha_restaurant/features/auth/domain/user.dart';

/// Les adresses des écrans de l'app.
///
/// Chaque espace a son adresse de base (/serveur, /cuisine…) et ses écrans
/// sont rangés dessous : le routeur vérifie ainsi qu'un membre du personnel
/// reste dans son propre espace.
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

  /// Liste des commandes d'un espace : « /serveur/commandes ».
  static String orders(UserRole role) => '${homeFor(role)}/commandes';

  /// Détail d'une commande : « /serveur/commandes/42 ».
  static String order(UserRole role, int id) => '${orders(role)}/$id';

  /// Modification des plats d'une commande.
  static String editOrder(UserRole role, int id) =>
      '${order(role, id)}/modifier';

  /// Nouvelle commande sur place pour une table.
  static String newTableOrder(
    UserRole role, {
    required int tableId,
    required int numero,
  }) => Uri(
    path: '${homeFor(role)}/nouvelle-commande',
    queryParameters: {'table': '$tableId', 'numero': '$numero'},
  ).toString();

  /// Encaissement d'une commande (caisse, administration).
  static String payOrder(UserRole role, int id) =>
      '${order(role, id)}/encaisser';

  /// Ticket de caisse PDF d'une commande payée.
  static String receipt(UserRole role, int id) => '${order(role, id)}/recu';

  /// Facture PDF d'une commande payée.
  static String invoice(UserRole role, int id) => '${order(role, id)}/facture';

  /// Journal de caisse.
  static String journal(UserRole role) => '${homeFor(role)}/journal';

  /// Rapport de caisse PDF d'une période (dates AAAA-MM-JJ).
  static String cashReport(UserRole role, (String, String) range) => Uri(
    path: '${journal(role)}/rapport',
    queryParameters: {'du': range.$1, 'au': range.$2},
  ).toString();

  /// Disponibilité des plats (cuisine, administration).
  static String menu(UserRole role) => '${homeFor(role)}/menu';

  /// Appels des tables (serveur appelé, addition demandée).
  static String calls(UserRole role) => '${homeFor(role)}/appels';

  /// Réservations de tables (service en salle, administration). Avec
  /// [pending] : directement les demandes à confirmer, toutes dates.
  static String reservations(UserRole role, {bool pending = false}) => Uri(
    path: '${homeFor(role)}/reservations',
    queryParameters: pending
        ? const {'filtre': pendingReservationsFilter}
        : null,
  ).toString();

  /// Valeur du paramètre « filtre » qui ouvre les demandes à confirmer.
  static const pendingReservationsFilter = 'a-confirmer';

  /// Tableau de bord (administration).
  static String dashboard(UserRole role) => '${homeFor(role)}/tableau-de-bord';

  /// Rapport journalier PDF d'une date (AAAA-MM-JJ).
  static String dailyReport(UserRole role, String date) => Uri(
    path: '${dashboard(role)}/rapport',
    queryParameters: {'date': date},
  ).toString();

  /// Catégories du menu (administration).
  static String categories(UserRole role) => '${menu(role)}/categories';

  /// Gestion des tables (administration).
  static String tables(UserRole role) => '${homeFor(role)}/tables';

  /// Les cartes QR de toutes les tables, à imprimer (PDF fabriqué dans
  /// l'app).
  static String qrCodes(UserRole role) => '${tables(role)}/qr-codes';

  /// La carte QR d'une seule table ; [numero] sert au titre de l'écran.
  static String tableQrCard(
    UserRole role, {
    required int id,
    required int numero,
  }) => '${tables(role)}/carte-qr/$id?numero=$numero';

  /// Comptes du personnel (administration).
  static String staff(UserRole role) => '${homeFor(role)}/comptes';

  /// Présentations par défaut de chaque espace (administration).
  static String displayDefaults(UserRole role) =>
      '${homeFor(role)}/presentations';

  /// Espaces qui ont la liste et le détail des commandes : seuls eux
  /// proposent « Voir » dans les notifications.
  static const rolesWithOrders = {
    UserRole.serveur,
    UserRole.cuisinier,
    UserRole.caissier,
    UserRole.admin,
  };

  /// Espaces qui ont l'écran des appels.
  static const rolesWithCalls = {
    UserRole.serveur,
    UserRole.caissier,
    UserRole.admin,
  };

  /// Espaces qui gèrent les réservations : l'API refuse les autres (403),
  /// et seuls eux écoutent le canal private-reservations.
  static const rolesWithReservations = {UserRole.serveur, UserRole.admin};

  /// Nouvelle commande à emporter.
  static String newTakeawayOrder(UserRole role) =>
      '${homeFor(role)}/nouvelle-commande?emporter=1';
}
