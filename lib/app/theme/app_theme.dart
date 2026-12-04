import 'package:furaha_restaurant/app/theme/brand_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Les deux thèmes de l'app : sombre (fidèle au catalogue, fond noir) et clair.
///
/// Repères communs aux deux thèmes :
/// - police Poppins (fournie avec l'app, voir pubspec.yaml) ;
/// - coins arrondis de 12 ;
/// - bouton principal orange avec texte noir.
abstract final class AppTheme {
  static const radius = 12.0;

  /// Bordure arrondie partagée par les boutons, les champs et les cartes.
  static final _shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(radius),
  );

  static final ThemeData dark = _build(
    const ColorScheme(
      brightness: Brightness.dark,
      primary: BrandColors.orange,
      onPrimary: BrandColors.black,
      primaryContainer: Color(0xFF4A2A08),
      onPrimaryContainer: BrandColors.peach,
      secondary: BrandColors.red,
      onSecondary: BrandColors.white,
      secondaryContainer: Color(0xFF4A2A08),
      onSecondaryContainer: BrandColors.peach,
      tertiary: BrandColors.gold,
      onTertiary: BrandColors.black,
      error: BrandColors.errorOnDark,
      onError: BrandColors.black,
      errorContainer: Color(0xFF3B0D10),
      onErrorContainer: Color(0xFFFFB4B4),
      surface: BrandColors.black,
      onSurface: BrandColors.white,
      onSurfaceVariant: BrandColors.grey,
      surfaceContainerLowest: BrandColors.black,
      surfaceContainerLow: Color(0xFF121212),
      surfaceContainer: BrandColors.darkCard,
      surfaceContainerHigh: Color(0xFF1E1E1E),
      surfaceContainerHighest: Color(0xFF262626),
      outline: Color(0xFF6B6B6B),
      outlineVariant: Color(0xFF2A2A2A),
      inverseSurface: BrandColors.lightGrey,
      onInverseSurface: BrandColors.ink,
      inversePrimary: BrandColors.orangeText,
      shadow: Color(0xFF000000),
      scrim: Color(0xFF000000),
      surfaceTint: Color(0x00000000),
    ),
    cardColor: BrandColors.darkCard,
  );

  static final ThemeData light = _build(
    const ColorScheme(
      brightness: Brightness.light,
      primary: BrandColors.orangeText,
      onPrimary: BrandColors.white,
      primaryContainer: BrandColors.peach,
      onPrimaryContainer: BrandColors.ink,
      secondary: BrandColors.red,
      onSecondary: BrandColors.white,
      secondaryContainer: BrandColors.peach,
      onSecondaryContainer: BrandColors.ink,
      tertiary: BrandColors.gold,
      onTertiary: BrandColors.black,
      error: BrandColors.red,
      onError: BrandColors.white,
      errorContainer: Color(0xFFFDE7E8),
      onErrorContainer: Color(0xFF7A0F16),
      surface: BrandColors.white,
      onSurface: BrandColors.black,
      onSurfaceVariant: BrandColors.secondaryTextLight,
      surfaceContainerLowest: BrandColors.white,
      surfaceContainerLow: Color(0xFFFAFAFA),
      surfaceContainer: BrandColors.lightCard,
      surfaceContainerHigh: Color(0xFFEEEEEE),
      surfaceContainerHighest: BrandColors.lightGrey,
      outline: Color(0xFF8A8A8A),
      outlineVariant: BrandColors.grey,
      inverseSurface: BrandColors.ink,
      onInverseSurface: BrandColors.white,
      inversePrimary: BrandColors.orange,
      shadow: Color(0xFF000000),
      scrim: Color(0xFF000000),
      surfaceTint: Color(0x00000000),
    ),
    cardColor: BrandColors.lightCard,
  );

  static ThemeData _build(ColorScheme scheme, {required Color cardColor}) {
    // 1. Thème de base : couleurs, police Poppins et graisses du catalogue.
    final base = ThemeData(
      colorScheme: scheme,
      fontFamily: 'Poppins',
      textTheme: _weights,
    );
    // Styles de texte complets (taille, couleur, police, graisse), à réutiliser
    // dans les composants ci-dessous.
    final textTheme = base.textTheme;
    final buttonText = textTheme.labelLarge?.copyWith(fontSize: 16);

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
        surfaceTintColor: const Color(0x00000000),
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
        // Le bouton principal reste orange vif avec un texte noir dans les
        // deux modes : contraste de 7,9:1, lisible au soleil comme le soir.
        style: FilledButton.styleFrom(
          backgroundColor: BrandColors.orange,
          foregroundColor: BrandColors.black,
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
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          selectedForegroundColor: BrandColors.black,
          selectedBackgroundColor: BrandColors.orange,
          side: BorderSide(color: scheme.outline),
          shape: _shape,
          textStyle: buttonText?.copyWith(fontSize: 14),
        ),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        surfaceTintColor: const Color(0x00000000),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: _shape,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
      // Onglets du bas : l'onglet ouvert est marqué d'une pastille orange,
      // icône noire (même contraste que le bouton principal).
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: const Color(0x00000000),
        indicatorColor: BrandColors.orange,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? BrandColors.black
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
      // Bouton flottant (« À emporter ») : orange et noir, comme le bouton
      // principal.
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: BrandColors.orange,
        foregroundColor: BrandColors.black,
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

  /// Graisses de Poppins, comme dans le catalogue :
  /// - Bold (700) pour les titres ;
  /// - Medium (500) pour les surtitres, les libellés et les boutons ;
  /// - Light (300) pour les paragraphes (`bodyLarge`, en 16, assez grand pour
  ///   rester lisible malgré la finesse du trait) ;
  /// - Regular (400) pour le texte courant et les petits textes.
  ///
  /// On ne donne que la graisse : `ThemeData` complète avec les tailles et
  /// les couleurs par défaut de Material 3, et applique la police Poppins.
  static const _bold = TextStyle(fontWeight: FontWeight.w700);
  static const _medium = TextStyle(fontWeight: FontWeight.w500);
  static const _regular = TextStyle(fontWeight: FontWeight.w400);
  static const _light = TextStyle(fontWeight: FontWeight.w300);
  static const _weights = TextTheme(
    displayLarge: _bold,
    displayMedium: _bold,
    displaySmall: _bold,
    headlineLarge: _bold,
    headlineMedium: _bold,
    headlineSmall: _bold,
    titleLarge: _bold,
    titleMedium: _medium,
    titleSmall: _medium,
    labelLarge: _medium,
    labelMedium: _medium,
    labelSmall: _medium,
    bodyLarge: _light,
    bodyMedium: _regular,
    bodySmall: _regular,
  );
}
