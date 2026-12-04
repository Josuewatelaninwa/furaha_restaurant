/// Le réseau Wi-Fi des clients, imprimé sur les cartes QR s'il est
/// renseigné.
///
/// Utile quand la page de commande n'est joignable que depuis le Wi-Fi du
/// restaurant (backend installé sur place) : le client doit s'y connecter
/// avant de scanner le code.
class GuestWifi {
  const GuestWifi({this.name = '', this.password = ''});

  /// Le nom du réseau, tel que les téléphones l'affichent.
  final String name;

  /// Le mot de passe, imprimé tel quel ; vide pour un réseau ouvert.
  final String password;

  /// Aucun réseau indiqué : rien n'est imprimé.
  bool get isEmpty => name.trim().isEmpty;

  @override
  bool operator ==(Object other) =>
      other is GuestWifi && other.name == name && other.password == password;

  @override
  int get hashCode => Object.hash(name, password);
}
