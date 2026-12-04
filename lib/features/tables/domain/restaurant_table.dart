import 'package:furaha_restaurant/core/network/json_reader.dart';

/// État d'une table, tel que l'API le donne.
enum TableStatus {
  libre('libre', 'Libre'),
  occupee('occupee', 'Occupée');

  const TableStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static TableStatus fromApi(String value) {
    for (final status in values) {
      if (status.apiValue == value) {
        return status;
      }
    }
    throw FormatException('Statut de table inconnu : $value');
  }
}

/// Une table du restaurant.
class RestaurantTable {
  const RestaurantTable({
    required this.id,
    required this.numero,
    required this.capacite,
    required this.statut,
    this.qrUrl,
  });

  /// Lit `{id, numero, capacite, statut, qr_url?}` (qr_url : admin seulement).
  factory RestaurantTable.fromJson(Map<String, dynamic> json) =>
      RestaurantTable(
        id: json.requireInt('id'),
        numero: json.requireInt('numero'),
        capacite: json.requireInt('capacite'),
        statut: TableStatus.fromApi(json.requireString('statut')),
        qrUrl: json.optionalString('qr_url'),
      );

  final int id;
  final int numero;

  /// Nombre de places.
  final int capacite;
  final TableStatus statut;

  /// Adresse de la page de commande par QR code (visible par l'admin).
  final String? qrUrl;
}
