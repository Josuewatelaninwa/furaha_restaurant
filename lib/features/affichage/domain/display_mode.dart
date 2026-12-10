import 'package:furaha_restaurant/features/auth/domain/user.dart';

/// Les façons de présenter une liste à l'écran.
///
/// Changer de présentation ne change jamais ce qui est affiché ni ce qu'on
/// peut faire (mêmes données, mêmes boutons, mêmes droits) : seulement la
/// disposition.
enum DisplayMode {
  list('Liste', 'Compacte : une ligne par élément'),
  cards('Cartes', 'Une carte détaillée par élément'),
  grid('Grille', 'Des tuiles avec photo'),
  table('Tableau', 'Des colonnes alignées'),
  plan('Plan', 'Les tables dessinées comme dans la salle'),
  kanban('Kanban', 'Une colonne par statut'),
  timeline('Chronologie', 'Les étapes sur une ligne du temps');

  const DisplayMode(this.label, this.description);

  final String label;

  /// Une phrase courte, affichée sous le nom dans le sélecteur.
  final String description;

  /// Le mode enregistré sous ce nom, ou `null` s'il n'existe pas (ou plus).
  static DisplayMode? fromName(String? name) {
    for (final mode in values) {
      if (mode.name == name) {
        return mode;
      }
    }
    return null;
  }
}

/// Les listes dont la présentation se choisit, chacune avec les seules
/// présentations qui lui conviennent (pas de plan pour des plats, pas de
/// grille de photos pour des paiements…).
enum DisplayModule {
  menuItems('plats', 'Plats', 'des plats', [
    DisplayMode.grid,
    DisplayMode.cards,
    DisplayMode.list,
  ]),
  categories('categories', 'Catégories', 'des catégories', [
    DisplayMode.grid,
    DisplayMode.cards,
    DisplayMode.list,
  ]),
  tables('tables', 'Tables', 'des tables', [
    DisplayMode.plan,
    DisplayMode.cards,
    DisplayMode.list,
  ]),
  orders('commandes', 'Commandes', 'des commandes', [
    DisplayMode.kanban,
    DisplayMode.cards,
    DisplayMode.list,
  ]),
  reservations('reservations', 'Réservations', 'des réservations', [
    DisplayMode.cards,
    DisplayMode.list,
    DisplayMode.kanban,
  ]),
  staff('comptes', 'Comptes', 'des comptes', [
    DisplayMode.cards,
    DisplayMode.table,
    DisplayMode.list,
  ]),
  payments('paiements', 'Paiements', 'des paiements', [
    DisplayMode.cards,
    DisplayMode.table,
    DisplayMode.list,
  ]),
  history('historique', 'Historique', 'de l’historique', [
    DisplayMode.timeline,
    DisplayMode.table,
  ]);

  const DisplayModule(this.key, this.label, this.ofWhat, this.modes);

  /// Nom stable, utilisé pour l'enregistrement sur l'appareil.
  final String key;
  final String label;

  /// « des plats », « de l’historique » : pour écrire « Présentation des
  /// plats ».
  final String ofWhat;

  /// Les présentations proposées pour cette liste.
  final List<DisplayMode> modes;

  /// La liste enregistrée sous ce nom, ou `null`.
  static DisplayModule? fromKey(String key) {
    for (final module in values) {
      if (module.key == key) {
        return module;
      }
    }
    return null;
  }

  /// Les listes que voit chaque rôle dans son espace.
  static List<DisplayModule> forRole(UserRole role) => switch (role) {
    UserRole.serveur => const [
      tables,
      orders,
      reservations,
      menuItems,
      history,
      payments,
    ],
    UserRole.cuisinier => const [orders, menuItems, history],
    UserRole.caissier => const [orders, payments, history],
    UserRole.admin => values,
  };

  /// La présentation d'origine (celle de l'app avant ce réglage). Elle
  /// dépend du rôle : le serveur voit les tables en cartes pour choisir
  /// vite, l'administration en liste pour les gérer ; la cuisine voit ses
  /// commandes en colonnes, les autres en cartes.
  DisplayMode originalFor(UserRole role) => switch (this) {
    tables => role == UserRole.serveur ? DisplayMode.cards : DisplayMode.list,
    orders =>
      role == UserRole.cuisinier ? DisplayMode.kanban : DisplayMode.cards,
    history => DisplayMode.timeline,
    reservations => DisplayMode.cards,
    menuItems || categories || staff || payments => DisplayMode.list,
  };
}

/// Les présentations enregistrées sur l'appareil.
class DisplayPreferences {
  const DisplayPreferences({this.byUser = const {}, this.byRole = const {}});

  /// Le choix de chaque personne : (numéro du compte, liste) → présentation.
  final Map<(int, DisplayModule), DisplayMode> byUser;

  /// Les présentations par défaut fixées par l'administration :
  /// (rôle, liste) → présentation.
  final Map<(UserRole, DisplayModule), DisplayMode> byRole;

  /// La présentation de [module] pour [user] : son propre choix, sinon
  /// celle que l'administration a fixée pour son rôle, sinon celle
  /// d'origine.
  DisplayMode resolve(User user, DisplayModule module) =>
      byUser[(user.id, module)] ?? roleDefault(user.role, module);

  /// La présentation proposée à [role] tant que personne n'a choisi.
  DisplayMode roleDefault(UserRole role, DisplayModule module) =>
      byRole[(role, module)] ?? module.originalFor(role);

  /// Vrai si la personne [userId] a choisi au moins une présentation.
  bool hasChoices(int userId) => byUser.keys.any((key) => key.$1 == userId);

  /// Une copie avec le choix de [userId] pour [module] (`null` : oublié).
  DisplayPreferences withUserChoice(
    int userId,
    DisplayModule module,
    DisplayMode? mode,
  ) => DisplayPreferences(
    byUser: _with(byUser, (userId, module), mode),
    byRole: byRole,
  );

  /// Une copie avec la présentation par défaut de [role] pour [module]
  /// (`null` : celle d'origine).
  DisplayPreferences withRoleDefault(
    UserRole role,
    DisplayModule module,
    DisplayMode? mode,
  ) => DisplayPreferences(
    byUser: byUser,
    byRole: _with(byRole, (role, module), mode),
  );

  static Map<K, DisplayMode> _with<K>(
    Map<K, DisplayMode> map,
    K key,
    DisplayMode? mode,
  ) {
    final copy = {...map};
    if (mode == null) {
      copy.remove(key);
    } else {
      copy[key] = mode;
    }
    return Map.unmodifiable(copy);
  }
}
