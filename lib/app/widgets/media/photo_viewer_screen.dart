import 'package:furaha_restaurant/app/theme/app_theme.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:material_ui/material_ui.dart';

/// Ouvre une photo en grand, par-dessus tous les écrans (onglets compris).
///
/// [image] : `NetworkPhoto.provider(url)` pour une photo de l'API,
/// `MemoryImage(octets)` pour une photo choisie sur le téléphone.
Future<void> showPhotoViewer(
  BuildContext context, {
  required ImageProvider image,
  required String title,
}) => Navigator.of(context, rootNavigator: true).push(
  MaterialPageRoute<void>(
    // Une croix au lieu de la flèche de retour : on « ferme » la photo.
    fullscreenDialog: true,
    builder: (_) => PhotoViewerScreen(image: image, title: title),
  ),
);

/// La visionneuse : la photo entière, sans déformation (`BoxFit.contain`),
/// qu'on agrandit en écartant deux doigts.
///
/// Toujours sur fond noir, même en mode clair : une photo se regarde mieux
/// ainsi, et le thème sombre garde les textes lisibles.
class PhotoViewerScreen extends StatelessWidget {
  const PhotoViewerScreen({
    super.key,
    required this.image,
    required this.title,
  });

  final ImageProvider image;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.dark,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: InteractiveViewer(
            maxScale: 4,
            child: Center(
              child: Image(
                image: image,
                fit: BoxFit.contain,
                semanticLabel: 'Photo$nbsp: $title',
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : const Center(child: CircularProgressIndicator()),
                errorBuilder: (context, error, stackTrace) => const MessageView(
                  icon: Icons.image_not_supported_outlined,
                  message:
                      'La photo n’a pas pu être chargée. Vérifiez la '
                      'connexion au serveur, puis rouvrez-la.',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
