import 'package:furaha_restaurant/app/theme/brand_colors.dart';
import 'package:furaha_restaurant/app/theme/off_palette_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Les deux thèmes de l'app : sombre (fond noir #101010) et clair (fond
/// blanc), construits uniquement sur les 5 couleurs de BrandColors
/// (IDENTITE_VISUELLE.md).
///
/// Repères communs aux deux thèmes :
/// - polices : Fraunces semi-gras pour les titres et les grands chiffres,
///   Manrope pour tout le reste (fournies avec l'app, voir pubspec.yaml) ;
/// - doré pour les éléments actifs : #F59E0B sur fond sombre, #8A5A00 sur
///   fond clair (jamais de texte #F59E0B sur fond clair) ;
/// - rouge pour les actions principales (bouton plein, bouton flottant),
///   avec un texte blanc ;
/// - coins arrondis de 12, sans ombre ni dégradé.
abstract final class AppTheme {
  static const radius = 12.0;

  /// Bordure arrondie partagée par les boutons, les champs et les cartes.
  static final _shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(radius),
  );

  /// Transparent (absence de couleur) : supprime la teinte que Material
  /// ajoute aux surfaces surélevées.
  static const _none = Color(0x00000000);

  /// [color] posé avec l'opacité [opacity] sur [base], puis aplati en une
  /// couleur opaque. Toutes les nuances du thème (gris des fonds et des
  /// bordures, fonds teintés de doré ou de rouge) sont tirées ainsi des
  /// couleurs de la marque, au lieu d'être inventées.
  static Color _tint(Color color, double opacity, Color base) =>
      Color.alphaBlend(color.withValues(alpha: opacity), base);

  // Contrastes vérifiés (WCAG AA : 4,5:1 pour le texte, 3:1 pour les
  // bordures et les éléments graphiques) :
  // - sombre : blanc sur noir 19:1, doré sur noir 8,9:1, noir sur doré 8,9:1,
  //   texte secondaire 8:1 sur la surface la plus claire, bordure 4,1:1 ;
  // - clair : noir sur blanc 19:1, doré foncé sur blanc 5,9:1, blanc sur doré
  //   foncé 5,9:1, texte secondaire 6,7:1 sur la surface la plus foncée,
  //   bordure 3,5:1 ;
  // - blanc sur rouge 5,2:1 (bouton principal, bandeau du slogan).

  static final ThemeData dark = _build(
    ColorScheme(
      brightness: Brightness.dark,
      primary: BrandColors.gold,
      onPrimary: BrandColors.black,
      primaryContainer: _tint(BrandColors.gold, 0.24, BrandColors.black),
      onPrimaryContainer: BrandColors.white,
      secondary: BrandColors.red,
      onSecondary: BrandColors.white,
      secondaryContainer: _tint(BrandColors.gold, 0.24, BrandColors.black),
      onSecondaryContainer: BrandColors.white,
      tertiary: BrandColors.gold,
      onTertiary: BrandColors.black,
      error: OffPaletteColors.errorOnDark,
      onError: BrandColors.black,
      errorContainer: _tint(BrandColors.red, 0.24, BrandColors.black),
      onErrorContainer: BrandColors.white,
      surface: BrandColors.black,
      onSurface: BrandColors.white,
      onSurfaceVariant: _tint(BrandColors.white, 0.78, BrandColors.black),
      surfaceContainerLowest: BrandColors.black,
      surfaceContainerLow: _tint(BrandColors.white, 0.03, BrandColors.black),
      surfaceContainer: _tint(BrandColors.white, 0.06, BrandColors.black),
      surfaceContainerHigh: _tint(BrandColors.white, 0.09, BrandColors.black),
      surfaceContainerHighest: _tint(
        BrandColors.white,
        0.13,
        BrandColors.black,
      ),
      outline: _tint(BrandColors.white, 0.42, BrandColors.black),
      outlineVariant: _tint(BrandColors.white, 0.16, BrandColors.black),
      inverseSurface: _tint(BrandColors.black, 0.06, BrandColors.white),
      onInverseSurface: BrandColors.black,
      inversePrimary: BrandColors.goldDark,
      shadow: BrandColors.black,
      scrim: BrandColors.black,
      surfaceTint: _none,
    ),
  );

  static final ThemeData light = _build(
    ColorScheme(
      brightness: Brightness.light,
      primary: BrandColors.goldDark,
      onPrimary: BrandColors.white,
      primaryContainer: _tint(BrandColors.gold, 0.20, BrandColors.white),
      onPrimaryContainer: BrandColors.black,
      secondary: BrandColors.red,
      onSecondary: BrandColors.white,
      secondaryContainer: _tint(BrandColors.gold, 0.20, BrandColors.white),
      onSecondaryContainer: BrandColors.black,
      tertiary: BrandColors.gold,
      onTertiary: BrandColors.black,
      error: BrandColors.red,
      onError: BrandColors.white,
      errorContainer: _tint(BrandColors.red, 0.10, BrandColors.white),
      onErrorContainer: BrandColors.black,
      surface: BrandColors.white,
      onSurface: BrandColors.black,
      onSurfaceVariant: _tint(BrandColors.black, 0.74, BrandColors.white),
      surfaceContainerLowest: BrandColors.white,
      surfaceContainerLow: _tint(BrandColors.black, 0.025, BrandColors.white),
      surfaceContainer: _tint(BrandColors.black, 0.045, BrandColors.white),
      surfaceContainerHigh: _tint(BrandColors.black, 0.07, BrandColors.white),
      surfaceContainerHighest: _tint(
        BrandColors.black,
        0.10,
        BrandColors.white,
      ),
      outline: _tint(BrandColors.black, 0.50, BrandColors.white),
      outlineVariant: _tint(BrandColors.black, 0.13, BrandColors.white),
      inverseSurface: BrandColors.black,
      onInverseSurface: BrandColors.white,
      inversePrimary: BrandColors.gold,
      shadow: BrandColors.black,
      scrim: BrandColors.black,
      surfaceTint: _none,
    ),
  );

  static ThemeData _build(ColorScheme scheme) {
    // 1. Thème de base : couleurs, Manrope par défaut, Fraunces pour les
    //    titres (voir _textTheme).
    final base = ThemeData(
      colorScheme: scheme,
      fontFamily: _body,
      textTheme: _textTheme,
    );
    // Styles de texte complets (taille, couleur, police, graisse), à réutiliser
    // dans les composants ci-dessous.
    final textTheme = base.textTheme;
    final buttonText = textTheme.labelLarge?.copyWith(fontSize: 16);
    final cardColor = scheme.surfaceContainer;

    OutlineInputBorder border(Color color, {double width = 1}) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    // 2. Réglages des composants (boutons, champs, cartes…).
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarThemeData(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: _none,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: cardColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: border(scheme.outline),
        enabledBorder: border(scheme.outline),
        focusedBorder: border(scheme.primary, width: 2),
        errorBorder: border(scheme.error),
        focusedErrorBorder: border(scheme.error, width: 2),
        disabledBorder: border(scheme.outlineVariant),
        errorMaxLines: 3,
      ),
      filledButtonTheme: FilledButtonThemeData(
        // Le bouton principal : rouge de la marque, texte blanc (5,2:1), dans
        // les deux modes. Un seul par écran ou par carte : le rouge reste
        // rare, comme le veut la marque.
        style: FilledButton.styleFrom(
          backgroundColor: BrandColors.red,
          foregroundColor: BrandColors.white,
          disabledBackgroundColor: scheme.onSurface.withValues(alpha: 0.12),
          disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.38),
          minimumSize: const Size(64, 52),
          shape: _shape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outline),
          minimumSize: const Size(64, 52),
          shape: _shape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          shape: _shape,
          textStyle: buttonText?.copyWith(fontSize: 14),
        ),
      ),
      // Choix sélectionné : doré et noir en sombre, doré foncé et blanc en
      // clair.
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          selectedForegroundColor: scheme.onPrimary,
          selectedBackgroundColor: scheme.primary,
          side: BorderSide(color: scheme.outline),
          shape: _shape,
          textStyle: buttonText?.copyWith(fontSize: 14),
        ),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        surfaceTintColor: _none,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: _shape,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
      // Onglets du bas : l'onglet ouvert est marqué d'une pastille dorée
      // (doré foncé en clair), icône noire en sombre et blanche en clair.
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: _none,
        indicatorColor: scheme.primary,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? scheme.onPrimary
                : scheme.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => textTheme.labelMedium?.copyWith(
            color: states.contains(WidgetState.selected)
                ? scheme.onSurface
                : scheme.onSurfaceVariant,
          ),
        ),
      ),
      // Bouton flottant (« À emporter ») : une action principale, donc rouge
      // et blanc comme le bouton plein.
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: BrandColors.red,
        foregroundColor: BrandColors.white,
        shape: _shape,
        extendedTextStyle: buttonText,
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
        actionTextColor: scheme.inversePrimary,
        shape: _shape,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: 0.35),
        selectionHandleColor: scheme.primary,
      ),
    );
  }

  /// Familles déclarées dans pubspec.yaml.
  static const _heading = 'Fraunces';
  static const _body = 'Manrope';

  /// Le TextTheme de l'app, défini une seule fois :
  /// - Fraunces semi-gras (600) pour les titres et les grands chiffres
  ///   (`display…`, `headline…`, `titleLarge`) ;
  /// - Manrope pour le reste : semi-gras (600) pour les sous-titres, les
  ///   libellés et les boutons, normal (400) pour le texte courant.
  ///
  /// On ne donne que la police et la graisse : `ThemeData` complète avec les
  /// tailles et les couleurs de Material 3, et applique Manrope partout où
  /// Fraunces n'est pas demandée. Les écrans ne choisissent jamais de
  /// police : ils prennent un de ces styles (`Theme.of(context).textTheme`).
  static const _title = TextStyle(
    fontFamily: _heading,
    fontWeight: FontWeight.w600,
  );
  static const _semiBold = TextStyle(fontWeight: FontWeight.w600);
  static const _medium = TextStyle(fontWeight: FontWeight.w500);
  static const _regular = TextStyle(fontWeight: FontWeight.w400);
  static const _textTheme = TextTheme(
    displayLarge: _title,
    displayMedium: _title,
    displaySmall: _title,
    headlineLarge: _title,
    headlineMedium: _title,
    headlineSmall: _title,
    titleLarge: _title,
    titleMedium: _semiBold,
    titleSmall: _semiBold,
    labelLarge: _semiBold,
    labelMedium: _medium,
    labelSmall: _medium,
    bodyLarge: _regular,
    bodyMedium: _regular,
    bodySmall: _regular,
  );
}
