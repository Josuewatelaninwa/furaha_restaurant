import 'package:furaha_restaurant/app/theme/brand_assets.dart';
import 'package:furaha_restaurant/app/theme/brand_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Les textes de la marque, écrits une seule fois pour toute l'app.
abstract final class BrandTexts {
  static const appName = 'Furaha Restaurant';

  /// Slogan provisoire de Furaha Restaurant (à remplacer par le définitif). `\u00A0` est une espace insécable : elle garde les
  /// guillemets français collés au texte, même en fin de ligne.
  static const slogan =
      '«\u00A0La joie de bien manger, à chaque table.\u00A0»';
}

/// Le logo de Furaha Restaurant (provisoire, voir assets/README.md). Il
/// porte ses propres couleurs : lisible sur fond clair comme sur fond sombre.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.height = 64});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      BrandAssets.logo,
      height: height,
      semanticLabel: 'Logo de Furaha Restaurant',
    );
  }
}

/// Petit titre en capitales espacées, en orange, placé au-dessus des grands
/// titres.
class KickerLabel extends StatelessWidget {
  const KickerLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text.toUpperCase(),
      // Le lecteur d'écran lit le texte normal plutôt que des capitales.
      semanticsLabel: text,
      style: theme.textTheme.labelMedium?.copyWith(
        color: theme.colorScheme.primary,
        letterSpacing: 2.4,
      ),
    );
  }
}

/// Grand titre en deux couleurs : [lead] dans la couleur du texte, puis
/// [highlight] en orange, à la ligne.
class TwoToneTitle extends StatelessWidget {
  const TwoToneTitle({
    super.key,
    required this.lead,
    required this.highlight,
    this.style,
  });

  final String lead;
  final String highlight;

  /// Style du titre ; par défaut `headlineMedium` du thème.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$lead\n'),
            TextSpan(
              text: highlight,
              style: TextStyle(color: theme.colorScheme.primary),
            ),
          ],
        ),
        style: (style ?? theme.textTheme.headlineMedium)?.copyWith(
          color: theme.colorScheme.onSurface,
        ),
      ),
    );
  }
}

/// Bandeau rouge du bas de page, avec le slogan en blanc.
///
/// Blanc sur ce rouge : contraste de 5:1, lisible même en petit texte.
class BrandFooterBand extends StatelessWidget {
  const BrandFooterBand({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ColoredBox(
      color: BrandColors.red,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          child: Text(
            BrandTexts.slogan,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: BrandColors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
