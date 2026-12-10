import 'package:material_ui/material_ui.dart';

/// Les chemins des ressources graphiques de l'app, écrits une seule fois.
///
/// Les logos sont les fichiers officiels de assets/brand/ : on ne les
/// modifie, ne les renomme et ne les redessine jamais (IDENTITE_VISUELLE.md).
/// Les écrans n'écrivent aucun chemin : ils passent par le widget BrandLogo
/// (lib/app/widgets/brand_widgets.dart), qui lit cette classe.
///
/// Chaque logo existe en 4 versions :
/// - `couleur-fond-sombre` : à poser sur un fond noir ou foncé ;
/// - `couleur-fond-clair` : à poser sur un fond blanc ou clair ;
/// - `mono-blanc` : une seule couleur, sur le rouge ou une image sombre ;
/// - `mono-noir` : une seule couleur, pour les PDF et l'impression en noir.
///
/// `abstract final` : cette classe ne sert qu'à ranger des constantes.
abstract final class BrandAssets {
  static const _horizontal = 'assets/brand/furaha-logos/horizontal';
  static const _compact = 'assets/brand/furaha-logos/compact';
  static const _symbol = 'assets/brand/furaha-icones/symbole';

  // --- Logo horizontal : symbole à gauche, nom à droite (160 px minimum) ---

  static const horizontalColorOnDark =
      '$_horizontal/furaha-logo-horizontal-couleur-fond-sombre.svg';
  static const horizontalColorOnLight =
      '$_horizontal/furaha-logo-horizontal-couleur-fond-clair.svg';
  static const horizontalMonoWhite =
      '$_horizontal/furaha-logo-horizontal-mono-blanc.svg';
  static const horizontalMonoBlack =
      '$_horizontal/furaha-logo-horizontal-mono-noir.svg';

  // --- Logo compact : symbole au-dessus du nom (96 px minimum) ---

  static const compactColorOnDark =
      '$_compact/furaha-logo-compact-couleur-fond-sombre.svg';
  static const compactColorOnLight =
      '$_compact/furaha-logo-compact-couleur-fond-clair.svg';
  static const compactMonoWhite =
      '$_compact/furaha-logo-compact-mono-blanc.svg';
  static const compactMonoBlack = '$_compact/furaha-logo-compact-mono-noir.svg';

  // --- Symbole seul, sans le nom (24 px minimum) ---

  static const symbolColorOnDark =
      '$_symbol/furaha-symbole-couleur-fond-sombre.svg';
  static const symbolColorOnLight =
      '$_symbol/furaha-symbole-couleur-fond-clair.svg';
  static const symbolMonoWhite = '$_symbol/furaha-symbole-mono-blanc.svg';
  static const symbolMonoBlack = '$_symbol/furaha-symbole-mono-noir.svg';

  // --- Choix de la bonne version selon le fond ---
  //
  // [background] : la luminosité du fond sur lequel le logo est posé
  // (Brightness.dark = fond sombre). Règle de la marque : fond sombre →
  // version « fond sombre », fond clair → version « fond clair », jamais
  // l'inverse. [mono] : version d'une seule couleur (blanc sur fond sombre
  // ou rouge, noir sur fond clair ou à l'impression).

  /// Le logo horizontal qui convient au fond [background].
  static String horizontal({
    required Brightness background,
    bool mono = false,
  }) => _pick(
    background,
    mono: mono,
    onDark: horizontalColorOnDark,
    onLight: horizontalColorOnLight,
    monoWhite: horizontalMonoWhite,
    monoBlack: horizontalMonoBlack,
  );

  /// Le logo compact qui convient au fond [background].
  static String compact({required Brightness background, bool mono = false}) =>
      _pick(
        background,
        mono: mono,
        onDark: compactColorOnDark,
        onLight: compactColorOnLight,
        monoWhite: compactMonoWhite,
        monoBlack: compactMonoBlack,
      );

  /// Le symbole qui convient au fond [background].
  static String symbol({required Brightness background, bool mono = false}) =>
      _pick(
        background,
        mono: mono,
        onDark: symbolColorOnDark,
        onLight: symbolColorOnLight,
        monoWhite: symbolMonoWhite,
        monoBlack: symbolMonoBlack,
      );

  static String _pick(
    Brightness background, {
    required bool mono,
    required String onDark,
    required String onLight,
    required String monoWhite,
    required String monoBlack,
  }) => switch ((background, mono)) {
    (Brightness.dark, false) => onDark,
    (Brightness.light, false) => onLight,
    (Brightness.dark, true) => monoWhite,
    (Brightness.light, true) => monoBlack,
  };

  // --- Polices (licence OFL), déclarées dans pubspec.yaml ---
  //
  // L'app les utilise par le thème (familles « Fraunces » et « Manrope ») ;
  // les PDF fabriqués dans l'app (cartes QR) lisent directement ces fichiers.

  /// Fraunces semi-gras (600) : titres et grands chiffres.
  static const fontHeading = 'assets/fonts/Fraunces-SemiBold.ttf';

  /// Manrope : texte courant (400), libellés (500, 600), accents (700).
  static const fontRegular = 'assets/fonts/Manrope-Regular.ttf';
  static const fontMedium = 'assets/fonts/Manrope-Medium.ttf';
  static const fontSemiBold = 'assets/fonts/Manrope-SemiBold.ttf';
  static const fontBold = 'assets/fonts/Manrope-Bold.ttf';
}
