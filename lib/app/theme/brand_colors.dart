import 'package:material_ui/material_ui.dart';

/// Les 5 couleurs de la marque Furaha Restaurant (IDENTITE_VISUELLE.md,
/// section 3), et aucune autre.
///
/// Le thème (app_theme.dart) est construit uniquement à partir d'elles :
/// les gris des fonds et des bordures sont des mélanges de [black] et de
/// [white]. Les rares couleurs qui ne viennent pas de la marque (statuts,
/// erreur en mode sombre) sont rangées à part, dans off_palette_colors.dart.
///
/// `abstract final` : cette classe ne sert qu'à ranger des constantes ;
/// on ne peut ni la créer ni en hériter.
abstract final class BrandColors {
  /// Noir : fonds sombres, texte principal sur fond clair.
  static const black = Color(0xFF101010);

  /// Doré : accents, éléments actifs, icônes, sur fond SOMBRE uniquement.
  /// Jamais de texte de cette couleur sur fond clair (contraste 2,2:1).
  static const gold = Color(0xFFF59E0B);

  /// Doré foncé : texte et liens dorés sur fond CLAIR (5,9:1 sur blanc).
  static const goldDark = Color(0xFF8A5A00);

  /// Rouge : actions principales et alertes, avec parcimonie
  /// (texte blanc dessus : 5,2:1).
  static const red = Color(0xFFD71920);

  /// Blanc : fonds clairs, texte sur fond sombre.
  static const white = Color(0xFFFFFFFF);
}
