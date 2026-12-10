import 'package:dio/dio.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/media/photo_picker.dart';

/// Les règles de l'API pour une photo envoyée (plat, photo de profil) :
/// JPG, PNG ou WebP, 2 048 Ko au plus.
///
/// L'app les vérifie avant l'envoi pour expliquer tout de suite ce qui ne
/// va pas ; le serveur vérifie de toute façon.
abstract final class PhotoUploadRules {
  /// 2 048 Ko (la règle `max:2048` de Laravel compte en kilo-octets).
  static const maxBytes = 2048 * 1024;

  /// Le message à afficher si [photo] ne respecte pas les règles, sinon
  /// `null`.
  static String? problemWith(PickedPhoto photo) {
    if (photo.format == null) {
      return 'Format non accepté$nbsp: choisissez une photo JPG, PNG ou '
          'WebP.';
    }
    if (photo.sizeInBytes > maxBytes) {
      return 'Cette photo pèse ${formatFileSize(photo.sizeInBytes)}, '
          'or le serveur accepte 2${nbsp}Mo au plus. Choisissez une photo '
          'plus légère.';
    }
    return null;
  }
}

/// La photo en pièce jointe d'un envoi « multipart » (comme un formulaire
/// web avec un fichier). Le nom porte l'extension du vrai format, reconnu
/// d'après le contenu du fichier : le serveur vérifie de la même façon.
MultipartFile photoMultipart(PickedPhoto photo) {
  final format = photo.format ?? PhotoFormat.jpeg;
  return MultipartFile.fromBytes(
    photo.bytes,
    filename: 'photo.${format.extension}',
    contentType: DioMediaType.parse(format.mimeType),
  );
}
