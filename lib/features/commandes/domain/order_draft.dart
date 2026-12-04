import 'package:furaha_restaurant/features/commandes/domain/order.dart';
import 'package:furaha_restaurant/features/menu/domain/menu.dart';

/// Une ligne du panier, avant l'envoi de la commande.
class DraftLine {
  const DraftLine({
    required this.menuItemId,
    required this.nom,
    required this.prix,
    required this.quantite,
    this.note = '',
  });

  final int menuItemId;
  final String nom;

  /// Prix affiché pour information : le serveur recalcule le total avec les
  /// prix de sa base de données.
  final double prix;
  final int quantite;
  final String note;

  double get sousTotal => prix * quantite;

  DraftLine copyWith({int? quantite, String? note}) => DraftLine(
    menuItemId: menuItemId,
    nom: nom,
    prix: prix,
    quantite: quantite ?? this.quantite,
    note: note ?? this.note,
  );
}

/// Le panier d'une commande en cours de saisie.
///
/// Objet « immuable » : chaque action renvoie un nouveau panier, ce qui rend
/// le code prévisible et facile à tester. Il respecte les limites de l'API :
/// 50 plats différents au plus, quantité de 1 à 50, une ligne par plat.
class OrderDraft {
  const OrderDraft({this.lines = const []});

  /// Reprend les plats d'une commande existante, pour la modifier.
  factory OrderDraft.fromOrder(Order order) => OrderDraft(
    lines: [
      for (final line in order.items)
        DraftLine(
          menuItemId: line.menuItemId,
          nom: line.displayName,
          prix: line.prixUnitaire,
          quantite: line.quantite,
          note: line.note ?? '',
        ),
    ],
  );

  static const maxLines = 50;
  static const maxQuantity = 50;
  static const maxNoteLength = 255;

  final List<DraftLine> lines;

  bool get isEmpty => lines.isEmpty;

  /// Nombre total d'articles.
  int get itemCount => lines.fold(0, (sum, line) => sum + line.quantite);

  /// Total indicatif (prix du menu × quantités).
  double get total => lines.fold(0, (sum, line) => sum + line.sousTotal);

  int quantityOf(int menuItemId) {
    for (final line in lines) {
      if (line.menuItemId == menuItemId) {
        return line.quantite;
      }
    }
    return 0;
  }

  /// Ajoute un plat (ou un exemplaire de plus s'il est déjà dans le panier).
  OrderDraft add(MenuItem item) {
    if (quantityOf(item.id) > 0) {
      return increment(item.id);
    }
    if (lines.length >= maxLines) {
      return this;
    }
    return OrderDraft(
      lines: [
        ...lines,
        DraftLine(
          menuItemId: item.id,
          nom: item.nom,
          prix: item.prix,
          quantite: 1,
        ),
      ],
    );
  }

  OrderDraft increment(int menuItemId) => _update(
    menuItemId,
    (line) => line.quantite >= maxQuantity
        ? line
        : line.copyWith(quantite: line.quantite + 1),
  );

  /// Retire un exemplaire ; la ligne disparaît à zéro.
  OrderDraft decrement(int menuItemId) => _update(
    menuItemId,
    (line) =>
        line.quantite <= 1 ? null : line.copyWith(quantite: line.quantite - 1),
  );

  OrderDraft remove(int menuItemId) => _update(menuItemId, (_) => null);

  OrderDraft setNote(int menuItemId, String note) => _update(
    menuItemId,
    (line) => line.copyWith(
      note: note.length > maxNoteLength
          ? note.substring(0, maxNoteLength)
          : note,
    ),
  );

  OrderDraft _update(
    int menuItemId,
    DraftLine? Function(DraftLine line) change,
  ) {
    return OrderDraft(
      lines: [
        for (final line in lines)
          if (line.menuItemId != menuItemId) line else ?change(line),
      ],
    );
  }

  /// Les lignes au format attendu par l'API (`items` de POST et PUT /orders).
  List<Map<String, Object>> toPayload() => [
    for (final line in lines)
      {
        'menu_item_id': line.menuItemId,
        'quantite': line.quantite,
        if (line.note.trim().isNotEmpty) 'note': line.note.trim(),
      },
  ];
}
