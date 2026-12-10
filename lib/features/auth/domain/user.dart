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
    this.photoUrl,
  });

  /// Lit `{id, name, email, role, actif, photo_url}` (réponses de /login, de
  /// /me et de /users).
  ///
  /// Lève une [FormatException] si le JSON est incomplet, et une
  /// [UnknownRoleException] si le rôle n'est pas géré par cette version.
  factory User.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final email = json['email'];
    final actif = json['actif'];
    final photoUrl = json['photo_url'];
    if (id is! int || name is! String || email is! String || actif is! bool) {
      throw const FormatException('Utilisateur incomplet dans la réponse.');
    }
    if (photoUrl != null && photoUrl is! String) {
      throw const FormatException('Photo de profil illisible.');
    }
    final role = UserRole.fromApi(json['role']);
    if (role == null) {
      throw UnknownRoleException('${json['role']}');
    }
    return User(
      id: id,
      name: name,
      email: email,
      role: role,
      actif: actif,
      photoUrl: photoUrl is String && photoUrl.isNotEmpty ? photoUrl : null,
    );
  }

  final int id;
  final String name;
  final String email;
  final UserRole role;
  final bool actif;

  /// Adresse complète de la photo de profil (réduite à 256 px par le
  /// serveur), ou `null` : l'avatar montre alors les initiales. Chaque envoi
  /// crée une nouvelle adresse : une photo en cache n'est jamais périmée.
  final String? photoUrl;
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
