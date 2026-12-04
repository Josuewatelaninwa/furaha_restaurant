/// Les rôles du personnel, avec la valeur exacte envoyée par l'API.
enum UserRole {
  admin('admin', 'Administration'),
  serveur('serveur', 'Service en salle'),
  cuisinier('cuisinier', 'Cuisine'),
  caissier('caissier', 'Caisse');

  const UserRole(this.apiValue, this.spaceLabel);

  /// Valeur du champ `role` dans le JSON de l'API.
  final String apiValue;

  /// Nom de l'espace de ce rôle dans l'app (ex. « Cuisine »).
  final String spaceLabel;

  /// Retrouve le rôle à partir de la valeur de l'API, ou `null` s'il est inconnu.
  static UserRole? fromApi(Object? value) {
    for (final role in values) {
      if (role.apiValue == value) {
        return role;
      }
    }
    return null;
  }
}

/// Le membre du personnel connecté.
///
/// Attention : l'utilisateur connecté a un champ `name`, alors que les objets
/// imbriqués de l'API (serveur, caissier, traite_par) utilisent `nom`.
class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.actif,
  });

  /// Lit `{id, name, email, role, actif}` (réponse de /login et de /me).
  ///
  /// Lève une [FormatException] si le JSON est incomplet, et une
  /// [UnknownRoleException] si le rôle n'est pas géré par cette version.
  factory User.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final email = json['email'];
    final actif = json['actif'];
    if (id is! int || name is! String || email is! String || actif is! bool) {
      throw const FormatException('Utilisateur incomplet dans la réponse.');
    }
    final role = UserRole.fromApi(json['role']);
    if (role == null) {
      throw UnknownRoleException('${json['role']}');
    }
    return User(id: id, name: name, email: email, role: role, actif: actif);
  }

  final int id;
  final String name;
  final String email;
  final UserRole role;
  final bool actif;
}

/// Le serveur a renvoyé un rôle que cette version de l'app ne connaît pas.
class UnknownRoleException implements Exception {
  const UnknownRoleException(this.role);

  final String role;

  String get message =>
      'Ce compte a un rôle (« $role ») que cette version de l’application '
      'ne gère pas. Contactez l’administrateur.';

  @override
  String toString() => 'UnknownRoleException: $role';
}
