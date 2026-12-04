import 'package:furaha_restaurant/core/network/json_reader.dart';

/// Les chiffres clés d'une période (GET /stats/summary).
class StatsSummary {
  const StatsSummary({
    required this.chiffreAffaires,
    required this.nombreCommandes,
    required this.panierMoyen,
    required this.tauxAnnulation,
    required this.tablesOccupees,
    required this.nombreTables,
    this.commandesSurPlace = 0,
    this.commandesEmporter = 0,
    this.variationChiffreAffaires,
    this.variationNombreCommandes,
  });

  /// Lit `{chiffre_affaires, nombre_commandes, panier_moyen,
  /// taux_annulation, tables_occupees, nombre_tables, commandes_par_type,
  /// variation: {chiffre_affaires, nombre_commandes}}`.
  factory StatsSummary.fromJson(Map<String, dynamic> json) {
    final byType = json.optionalMap('commandes_par_type');
    final variation = json.optionalMap('variation');
    return StatsSummary(
      chiffreAffaires: json.requireNumber('chiffre_affaires'),
      nombreCommandes: json.requireInt('nombre_commandes'),
      panierMoyen: json.requireNumber('panier_moyen'),
      tauxAnnulation: json.requireNumber('taux_annulation'),
      tablesOccupees: json.requireInt('tables_occupees'),
      nombreTables: json.requireInt('nombre_tables'),
      commandesSurPlace: byType?.optionalInt('sur_place') ?? 0,
      commandesEmporter: byType?.optionalInt('emporter') ?? 0,
      variationChiffreAffaires: variation?.optionalNumber('chiffre_affaires'),
      variationNombreCommandes: variation?.optionalNumber('nombre_commandes'),
    );
  }

  /// Total encaissé sur la période.
  final double chiffreAffaires;

  /// Commandes validées, hors annulations.
  final int nombreCommandes;

  /// Montant moyen d'une commande payée.
  final double panierMoyen;

  /// Part des commandes annulées, en pourcentage (12.5 pour 12,5 %).
  final double tauxAnnulation;

  /// Occupation des tables en ce moment (pas sur la période).
  final int tablesOccupees;
  final int nombreTables;

  final int commandesSurPlace;
  final int commandesEmporter;

  /// Évolution en % par rapport à la période précédente de même durée ;
  /// `null` quand la comparaison est impossible (période précédente vide).
  final double? variationChiffreAffaires;
  final double? variationNombreCommandes;
}

/// Les ventes d'une journée (GET /stats/sales-by-day).
class DailySales {
  const DailySales({
    required this.date,
    required this.chiffreAffaires,
    required this.nombreCommandes,
  });

  /// Lit `{date: "2026-12-03", chiffre_affaires, nombre_commandes}`.
  factory DailySales.fromJson(Map<String, dynamic> json) {
    final date = DateTime.tryParse(json.requireString('date'));
    if (date == null) {
      throw const FormatException('Champ « date » : date attendue.');
    }
    return DailySales(
      date: date,
      chiffreAffaires: json.requireNumber('chiffre_affaires'),
      nombreCommandes: json.requireInt('nombre_commandes'),
    );
  }

  /// Le jour (à minuit).
  final DateTime date;
  final double chiffreAffaires;
  final int nombreCommandes;
}

/// Un plat du classement des meilleures ventes (GET /stats/top-items).
class TopItem {
  const TopItem({
    required this.menuItemId,
    required this.nom,
    required this.quantiteTotale,
    required this.chiffreAffaires,
  });

  /// Lit `{menu_item_id, nom, quantite_totale, chiffre_affaires}`.
  factory TopItem.fromJson(Map<String, dynamic> json) => TopItem(
    menuItemId: json.requireInt('menu_item_id'),
    nom: json.requireString('nom'),
    quantiteTotale: json.requireInt('quantite_totale'),
    chiffreAffaires: json.requireNumber('chiffre_affaires'),
  );

  final int menuItemId;
  final String nom;

  /// Nombre de portions vendues sur la période.
  final int quantiteTotale;
  final double chiffreAffaires;
}

/// Tout ce qu'affiche le tableau de bord pour une période.
class Dashboard {
  const Dashboard({
    required this.summary,
    required this.days,
    required this.topItems,
  });

  final StatsSummary summary;
  final List<DailySales> days;
  final List<TopItem> topItems;
}
