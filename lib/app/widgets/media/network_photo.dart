import 'dart:math' as math;

import 'package:furaha_restaurant/app/widgets/media/image_placeholder.dart';
import 'package:material_ui/material_ui.dart';

/// Une photo dont l'API donne l'adresse complète (par exemple `image_url`
/// d'un plat), recadrée pour remplir sa place sans être déformée
/// (`BoxFit.cover` : la photo garde ses proportions, les bords qui
/// dépassent sont coupés).
///
/// - pas d'adresse : l'emplacement [ImagePlaceholder] avec [placeholderIcon] ;
/// - pendant le chargement : le même emplacement, puis la photo en fondu ;
/// - téléchargement impossible : un emplacement « Photo indisponible ».
///
/// [placeholder] remplace ces emplacements par un autre widget (les
/// initiales d'un avatar, par exemple).
///
/// La taille vient du parent (SizedBox, AspectRatio…). La photo est décodée
/// à la taille affichée : une liste de miniatures reste légère en mémoire,
/// même quand les originaux sont grands.
class NetworkPhoto extends StatelessWidget {
  const NetworkPhoto({
    super.key,
    required this.url,
    this.placeholderIcon = Icons.image_outlined,
    this.placeholder,
    this.semanticLabel,
  });

  final String? url;
  final IconData placeholderIcon;
  final Widget? placeholder;

  /// Ce que lit le lecteur d'écran ; `null` : photo décorative (le nom du
  /// plat est déjà écrit à côté).
  final String? semanticLabel;

  /// L'adresse d'une photo, prête pour [Image] ou la visionneuse.
  ///
  /// Sur le web, si le serveur des photos n'autorise pas l'app à les lire
  /// (règle CORS du navigateur), Flutter les affiche avec une balise HTML
  /// `<img>`, qui n'est pas soumise à cette règle.
  static ImageProvider provider(String url) => NetworkImage(
    url,
    webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
  );

  /// La largeur de décodage, en pixels de l'écran, pour remplir [box].
  ///
  /// Une photo plus large que haute (jusqu'au format 3:2, celui de la
  /// plupart des appareils photo) doit être décodée assez large pour couvrir
  /// aussi la hauteur : d'où le facteur 1,5. `null` (taille d'origine) si
  /// la place n'est pas bornée.
  static int? decodeWidth(Size box, double pixelRatio) {
    if (!box.width.isFinite || box.width <= 0) {
      return null;
    }
    final height = box.height.isFinite ? box.height : box.width;
    return (math.max(box.width, height * 1.5) * pixelRatio).ceil();
  }

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    final placeholder =
        this.placeholder ?? ImagePlaceholder(icon: placeholderIcon);
    if (url == null || url.isEmpty) {
      return placeholder;
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = decodeWidth(
          constraints.biggest,
          MediaQuery.devicePixelRatioOf(context),
        );
        return Image(
          image: ResizeImage.resizeIfNeeded(width, null, provider(url)),
          fit: BoxFit.cover,
          width: constraints.hasBoundedWidth ? constraints.maxWidth : null,
          height: constraints.hasBoundedHeight ? constraints.maxHeight : null,
          semanticLabel: semanticLabel,
          excludeFromSemantics: semanticLabel == null,
          // Garde la photo affichée pendant qu'une nouvelle se charge.
          gaplessPlayback: true,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
            // Déjà en mémoire : affichée tout de suite, sans fondu.
            if (wasSynchronouslyLoaded) {
              return child;
            }
            return Stack(
              fit: StackFit.expand,
              children: [
                placeholder,
                AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: child,
                ),
              ],
            );
          },
          errorBuilder: (context, error, stackTrace) =>
              this.placeholder ??
              const ImagePlaceholder(
                icon: Icons.image_not_supported_outlined,
                semanticLabel: 'Photo indisponible',
              ),
        );
      },
    );
  }
}
