import 'package:furaha_restaurant/core/network/json_reader.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';

/// Sur place (avec une table) ou à emporter (avec le nom du client).
enum OrderType {
  surPlace('sur_place', 'Sur place'),
  emporter('emporter', 'À emporter');

  const OrderType(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static OrderType fromApi(String value) {
    for (final type in values) {
      if (type.apiValue == value) {
        return type;
      }
    }
    throw FormatException('Type de commande inconnu : $value');
  }
}

/// Les statuts d'une commande, dans l'ordre de son parcours.
enum OrderStatus {
  aValider('a_valider', 'À valider'),
  enAttente('en_attente', 'En attente'),
  enPreparation('en_preparation', 'En préparation'),
  prete('prete', 'Prête'),
  servie('servie', 'Servie'),
  payee('payee', 'Payée'),
  annulee('annulee', 'Annulée');

  const OrderStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static OrderStatus fromApi(String value) {
    for (final status in values) {
      if (status.apiValue == value) {
        return status;
      }
    }
    throw FormatException('Statut de commande inconnu : $value');
  }

  /// Vrai tant que la commande n'est ni payée ni annulée.
  bool get isActive => this != payee && this != annulee;

  /// Les statuts suivants que ce rôle peut choisir.
  ///
  /// Copie des règles du backend (app/Enums/OrderStatus.php) : l'app ne
  /// montre que les boutons utiles, et le serveur vérifie de toute façon.
  /// Le passage à « payée » se fait par un paiement (caisse), pas ici.
  List<OrderStatus> nextFor(UserRole role) {
    final serviceOrAdmin = role == UserRole.serveur || role == UserRole.admin;
    final kitchenOrAdmin = role == UserRole.cuisinier || role == UserRole.admin;
    final admin = role == UserRole.admin;
    return switch (this) {
      aValider => [
        if (serviceOrAdmin) ...[enAttente, annulee],
      ],
      enAttente => [
        if (kitchenOrAdmin) enPreparation,
        if (serviceOrAdmin) annulee,
      ],
      enPreparation => [if (kitchenOrAdmin) prete, if (admin) annulee],
      prete => [if (serviceOrAdmin) servie, if (admin) annulee],
      servie => [if (admin) annulee],
      payee || annulee => const [],
    };
  }

  /// Libellé du bouton qui fait passer de ce statut à [next].
  String actionLabel(OrderStatus next) => switch ((this, next)) {
    (aValider, enAttente) => 'Valider la commande',
    (aValider, annulee) => 'Refuser la commande',
    (_, enPreparation) => 'Commencer la préparation',
    (_, prete) => 'Marquer comme prête',
    (_, servie) => 'Marquer comme servie',
    (_, annulee) => 'Annuler la commande',
    _ => next.label,
  };
}

/// Une ligne de commande : un plat, sa quantité et une éventuelle note.
class OrderLine {
  const OrderLine({
    required this.id,
    required this.menuItemId,
    required this.quantite,
    required this.prixUnitaire,
    required this.sousTotal,
    this.nom,
    this.note,
  });

  factory OrderLine.fromJson(Map<String, dynamic> json) => OrderLine(
    id: json.requireInt('id'),
    menuItemId: json.requireInt('menu_item_id'),
    nom: json.optionalString('nom'),
    quantite: json.requireInt('quantite'),
    prixUnitaire: json.requireNumber('prix_unitaire'),
    sousTotal: json.requireNumber('sous_total'),
    note: json.optionalString('note'),
  );

  final int id;
  final int menuItemId;

  /// Nom du plat (absent si l'API ne l'a pas chargé).
  final String? nom;
  final int quantite;
  final double prixUnitaire;
  final double sousTotal;
  final String? note;

  String get displayName => nom ?? 'Plat n° $menuItemId';
}

/// Un paiement enregistré sur une commande (détail dans l'espace Caisse).
class OrderPayment {
  const OrderPayment({
    required this.id,
    required this.montant,
    required this.mode,
    this.orderId,
    this.paidAt,
    this.caissierNom,
    this.rendu,
  });

  /// Lit `{id, order_id, montant, mode, caissier?, paid_at, rendu?}`.
  factory OrderPayment.fromJson(Map<String, dynamic> json) => OrderPayment(
    id: json.requireInt('id'),
    orderId: json.optionalInt('order_id'),
    montant: json.requireNumber('montant'),
    mode: json.requireString('mode'),
    caissierNom: json.optionalMap('caissier')?.optionalString('nom'),
    paidAt: json.optionalDate('paid_at'),
    rendu: json.optionalNumber('rendu'),
  );

  final int id;
  final int? orderId;
  final double montant;

  /// especes, carte ou mobile_money.
  final String mode;
  final String? caissierNom;
  final DateTime? paidAt;

  /// Monnaie rendue au client (paiement en espèces), si l'API la donne.
  final double? rendu;
}

/// Une commande, telle que l'API la renvoie.
class Order {
  const Order({
    required this.id,
    required this.type,
    required this.statut,
    required this.total,
    required this.montantPaye,
    required this.resteAPayer,
    this.origine = 'serveur',
    this.nomClient,
    this.tableId,
    this.tableNumero,
    this.serveurId,
    this.serveurNom,
    this.items = const [],
    this.payments = const [],
    this.createdAt,
    this.validatedAt,
    this.preparationStartedAt,
    this.readyAt,
    this.servedAt,
  });

  /// Lit une commande. Les clés `table`, `serveur`, `items` et `payments`
  /// peuvent être absentes (relations non chargées) : elles sont facultatives.
  factory Order.fromJson(Map<String, dynamic> json) {
    final table = json.optionalMap('table');
    final serveur = json.optionalMap('serveur');
    return Order(
      id: json.requireInt('id'),
      type: OrderType.fromApi(json.requireString('type')),
      statut: OrderStatus.fromApi(json.requireString('statut')),
      origine: json.optionalString('origine') ?? 'serveur',
      nomClient: json.optionalString('nom_client'),
      total: json.requireNumber('total'),
      montantPaye: json.optionalNumber('montant_paye') ?? 0,
      resteAPayer:
          json.optionalNumber('reste_a_payer') ?? json.requireNumber('total'),
      tableId: table?.requireInt('id'),
      tableNumero: table?.requireInt('numero'),
      serveurId: serveur?.requireInt('id'),
      serveurNom: serveur?.optionalString('nom'),
      items: [
        for (final item in json.mapList('items')) OrderLine.fromJson(item),
      ],
      payments: [
        for (final payment in json.mapList('payments'))
          OrderPayment.fromJson(payment),
      ],
      createdAt: json.optionalDate('created_at'),
      validatedAt: json.optionalDate('validated_at'),
      preparationStartedAt: json.optionalDate('preparation_started_at'),
      readyAt: json.optionalDate('ready_at'),
      servedAt: json.optionalDate('served_at'),
    );
  }

  final int id;
  final OrderType type;
  final OrderStatus statut;

  /// « serveur » (prise par le personnel) ou « qr » (passée par le client).
  final String origine;
  final String? nomClient;
  final double total;
  final double montantPaye;
  final double resteAPayer;
  final int? tableId;
  final int? tableNumero;
  final int? serveurId;
  final String? serveurNom;
  final List<OrderLine> items;
  final List<OrderPayment> payments;
  final DateTime? createdAt;
  final DateTime? validatedAt;
  final DateTime? preparationStartedAt;
  final DateTime? readyAt;
  final DateTime? servedAt;

  bool get fromQrCode => origine == 'qr';

  /// « Table 4 », ou « À emporter · Mme Kalala ».
  String get title {
    if (type == OrderType.emporter) {
      final client = nomClient;
      return client == null || client.isEmpty
          ? OrderType.emporter.label
          : '${OrderType.emporter.label} · $client';
    }
    return tableNumero == null ? 'Sur place' : 'Table $tableNumero';
  }

  /// Nombre total d'articles (somme des quantités).
  int get itemCount => items.fold(0, (sum, line) => sum + line.quantite);

  /// Les plats ne se modifient que tant que la cuisine n'a pas commencé.
  bool get canEditItems => statut == OrderStatus.enAttente;

  /// Les rôles qui peuvent ouvrir le ticket de caisse et la facture : ceux
  /// qu'autorise l'API (`role:caissier,admin,serveur` sur
  /// /orders/{id}/receipt et /orders/{id}/invoice). Pas la cuisine.
  static const documentRoles = {
    UserRole.admin,
    UserRole.caissier,
    UserRole.serveur,
  };

  /// Vrai si [role] peut ouvrir le ticket de caisse et la facture de cette
  /// commande : elle doit être payée (sinon l'API répond 409). Un serveur
  /// ne voit que ses propres commandes payées, comme l'exige aussi l'API.
  bool hasDocumentsFor(UserRole role) =>
      statut == OrderStatus.payee && documentRoles.contains(role);
}
