import 'package:material_ui/material_ui.dart';

/// L'emplacement d'une image absente : un fond gris du thème et une icône
/// au centre, à la taille de l'image qu'il remplace.
///
/// Il sert quand l'API ne donne pas de photo, pendant le chargement, et
/// quand la photo ne peut pas être téléchargée. Contraste de l'icône :
/// 6,9:1 en clair, 11,1:1 en sombre.
class ImagePlaceholder extends StatelessWidget {
  const ImagePlaceholder({
    super.key,
    this.icon = Icons.image_outlined,
    this.semanticLabel,
  });

  final IconData icon;

  /// Ce que lit le lecteur d'écran (par exemple « Photo indisponible »).
  /// `null` : l'emplacement est purement décoratif.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        // L'icône suit la taille de l'emplacement : discrète en miniature,
        // plus grande sur une carte, sans jamais déborder.
        final side = constraints.biggest.shortestSide;
        final iconSize = side.isFinite ? (side * 0.4).clamp(16.0, 56.0) : 32.0;
        return Semantics(
          label: semanticLabel,
          image: semanticLabel != null,
          excludeSemantics: true,
          child: ColoredBox(
            color: scheme.surfaceContainerHighest,
            child: Center(
              child: Icon(icon, size: iconSize, color: scheme.onSurfaceVariant),
            ),
          ),
        );
      },
    );
  }
}
