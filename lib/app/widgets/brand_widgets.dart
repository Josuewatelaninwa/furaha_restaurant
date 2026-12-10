import 'package:flutter_svg/flutter_svg.dart';
import 'package:furaha_restaurant/app/theme/brand_assets.dart';
import 'package:furaha_restaurant/app/theme/brand_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Les textes de la marque, écrits une seule fois pour toute l'app.
abstract final class BrandTexts {
  static const appName = 'Furaha Restaurant';

  /// Slogan provisoire de Furaha Restaurant (à remplacer par le définitif). `\u00A0` est une espace insécable : elle garde les
  /// guillemets français collés au texte, même en fin de ligne.
  static const slogan = '«\u00A0La joie de bien manger, à chaque table.\u00A0»';
}

/// Les trois formes du logo officiel (IDENTITE_VISUELLE.md, section 2).
enum BrandLogoShape {
  /// Symbole à gauche, nom à droite : en-têtes, barres latérales, menus
  /// larges, en-tête des cartes QR. 160 px de large au minimum.
  horizontal(minWidth: 160, aspectRatio: 563.35 / 192),

  /// Symbole au-dessus du nom : écran de démarrage, écran de connexion.
  /// 96 px de large au minimum.
  compact(minWidth: 96, aspectRatio: 272.6 / 281.4),

  /// Symbole seul : petite barre, avatar, chargement, état vide, et partout
  /// où un logo complet serait trop petit. 24 px au minimum.
  symbol(minWidth: 24, aspectRatio: 1);

  const BrandLogoShape({required this.minWidth, required this.aspectRatio});

  /// Largeur minimale à l'écran, en pixels logiques.
  final double minWidth;

  /// Largeur divisée par hauteur, d'après le viewBox du fichier SVG.
  final double aspectRatio;
}

/// Le logo officiel de Furaha Restaurant, lu dans les fichiers SVG de
/// assets/brand/ (jamais redessiné).
///
/// La version suit le fond : couleur « fond sombre » sur fond sombre,
/// « fond clair » sur fond clair, jamais l'inverse. Par défaut, le fond est
/// celui du thème en cours ; [background] le précise quand le logo est posé
/// sur autre chose (bandeau, photo). [mono] : version d'une seule couleur
/// (blanc sur fond sombre ou rouge, noir sur fond clair).
///
/// Zone de protection (1/4 de la hauteur du symbole, sans texte, bouton ni
/// bord d'écran) : les fichiers horizontal et compact la contiennent déjà
/// (marge de 32 unités autour d'un symbole de 128) ; pour le symbole seul,
/// ce widget l'ajoute autour du dessin.
///
/// Le lecteur d'écran annonce « Furaha Restaurant ». Le nom est déjà dessiné
/// dans les logos horizontal et compact : ne pas le réécrire à côté.
class BrandLogo extends StatelessWidget {
  /// Logo horizontal, [width] de 160 au moins.
  const BrandLogo.horizontal({
    super.key,
    this.width = 200,
    this.mono = false,
    this.background,
  }) : shape = BrandLogoShape.horizontal,
       assert(width >= 160, 'Logo horizontal : 160 px au minimum.');

  /// Logo compact, [width] de 96 au moins.
  const BrandLogo.compact({
    super.key,
    this.width = 140,
    this.mono = false,
    this.background,
  }) : shape = BrandLogoShape.compact,
       assert(width >= 96, 'Logo compact : 96 px au minimum.');

  /// Symbole seul, de [size] × [size] (24 au moins), entouré de sa zone de
  /// protection.
  const BrandLogo.symbol({
    super.key,
    double size = 48,
    this.mono = false,
    this.background,
  }) : width = size,
       shape = BrandLogoShape.symbol,
       assert(size >= 24, 'Symbole : 24 px au minimum.');

  final BrandLogoShape shape;

  /// Largeur du dessin ; la hauteur en découle (le logo n'est jamais
  /// déformé).
  final double width;

  final bool mono;

  /// Luminosité du fond sous le logo ; par défaut, celle du thème.
  final Brightness? background;

  @override
  Widget build(BuildContext context) {
    final onBackground = background ?? Theme.of(context).brightness;
    final asset = switch (shape) {
      BrandLogoShape.horizontal => BrandAssets.horizontal(
        background: onBackground,
        mono: mono,
      ),
      BrandLogoShape.compact => BrandAssets.compact(
        background: onBackground,
        mono: mono,
      ),
      BrandLogoShape.symbol => BrandAssets.symbol(
        background: onBackground,
        mono: mono,
      ),
    };
    // Largeur et hauteur fixées dès le départ : la place est réservée avant
    // même que le fichier soit lu, rien ne saute à l'affichage.
    final logo = SvgPicture.asset(
      asset,
      width: width,
      height: width / shape.aspectRatio,
      semanticsLabel: BrandTexts.appName,
    );
    if (shape != BrandLogoShape.symbol) return logo;
    return Padding(padding: EdgeInsets.all(width / 4), child: logo);
  }
}

/// Petit titre en capitales espacées, en doré (doré foncé sur fond clair),
/// placé au-dessus des grands titres.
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
/// [highlight] en doré (doré foncé sur fond clair), à la ligne.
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
/// Blanc sur le rouge de la marque : contraste de 5,2:1, lisible même en
/// petit texte.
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
            style: textTheme.labelLarge?.copyWith(color: BrandColors.white),
          ),
        ),
      ),
    );
  }
}
