import 'package:furaha_restaurant/core/network/json_reader.dart';

/// Ce que demande le client depuis le QR code de sa table.
enum ServiceCallType {
  serveur('serveur', 'Appel d’un serveur'),
  addition('addition', 'Demande d’addition');

  const ServiceCallType(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static ServiceCallType fromApi(String value) {
    for (final type in values) {
      if (type.apiValue == value) {
        return type;
      }
    }
    throw FormatException('Type d’appel inconnu : $value');
  }
}

/// En attente, ou déjà pris en charge par un membre du personnel.
enum ServiceCallStatus {
  enAttente('en_attente', 'En attente'),
  traite('traite', 'Traités');

  const ServiceCallStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static ServiceCallStatus fromApi(String value) {
    for (final status in values) {
      if (status.apiValue == value) {
        return status;
      }
    }
    throw FormatException('Statut d’appel inconnu : $value');
  }
}

/// Un appel d'une table : « appeler un serveur » ou « demander l'addition ».
class ServiceCall {
  const ServiceCall({
    required this.id,
    required this.type,
    required this.statut,
    this.tableId,
    this.tableNumero,
    this.traiteParNom,
    this.createdAt,
    this.traiteAt,
  });

  /// Lit `{id, type, statut, table?, traite_par?, created_at, traite_at}`.
  factory ServiceCall.fromJson(Map<String, dynamic> json) {
    final table = json.optionalMap('table');
    return ServiceCall(
      id: json.requireInt('id'),
      type: ServiceCallType.fromApi(json.requireString('type')),
      statut: ServiceCallStatus.fromApi(json.requireString('statut')),
      tableId: table?.requireInt('id'),
      tableNumero: table?.requireInt('numero'),
      traiteParNom: json.optionalMap('traite_par')?.optionalString('nom'),
      createdAt: json.optionalDate('created_at'),
      traiteAt: json.optionalDate('traite_at'),
    );
  }

  final int id;
  final ServiceCallType type;
  final ServiceCallStatus statut;
  final int? tableId;
  final int? tableNumero;
  final String? traiteParNom;
  final DateTime? createdAt;
  final DateTime? traiteAt;

  String get tableLabel => tableNumero == null ? 'Table' : 'Table $tableNumero';

  /// La phrase de la notification : « Table 4 demande l’addition. »
  String get notice => switch (type) {
    ServiceCallType.serveur => '$tableLabel appelle un serveur.',
    ServiceCallType.addition => '$tableLabel demande l’addition.',
  };
}
