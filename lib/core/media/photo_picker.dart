import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

/// D'où vient la photo : la galerie du téléphone ou l'appareil photo.
enum PhotoSource { gallery, camera }

/// Les formats d'image, reconnus d'après les premiers octets du fichier
/// (sa « signature »), pas d'après son nom : un nom peut mentir, le
/// contenu non. Le serveur vérifie de la même façon.
enum PhotoFormat {
  jpeg('JPG', 'jpg', 'image/jpeg'),
  png('PNG', 'png', 'image/png'),
  webp('WebP', 'webp', 'image/webp');

  const PhotoFormat(this.label, this.extension, this.mimeType);

  final String label;
  final String extension;
  final String mimeType;

  /// Le format de [bytes], ou `null` s'il n'est pas reconnu (HEIC, GIF…).
  static PhotoFormat? detect(Uint8List bytes) {
    bool startsWith(List<int> signature, [int offset = 0]) {
      if (bytes.length < offset + signature.length) {
        return false;
      }
      for (var i = 0; i < signature.length; i++) {
        if (bytes[offset + i] != signature[i]) {
          return false;
        }
      }
      return true;
    }

    if (startsWith(const [0xFF, 0xD8, 0xFF])) {
      return jpeg;
    }
    if (startsWith(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
      return png;
    }
    // « RIFF » … « WEBP »
    if (startsWith(const [0x52, 0x49, 0x46, 0x46]) &&
        startsWith(const [0x57, 0x45, 0x42, 0x50], 8)) {
      return webp;
    }
    return null;
  }
}

/// Une photo choisie sur le téléphone, prête à être envoyée.
class PickedPhoto {
  const PickedPhoto(this.bytes);

  final Uint8List bytes;

  PhotoFormat? get format => PhotoFormat.detect(bytes);

  int get sizeInBytes => bytes.length;
}

/// Comment réduire la photo choisie avant de l'envoyer : plus grand côté
/// gardé et qualité de la recompression JPEG (de 0 à 100).
///
/// La réduction se fait sur le téléphone, par le système : la photo pèse
/// moins lourd, s'envoie plus vite et reste sous la limite de 2 Mo.
class PhotoPickSettings {
  const PhotoPickSettings({required this.maxSide, required this.quality});

  /// La photo d'un plat : assez nette pour un écran, et bien plus légère
  /// qu'une photo d'appareil (souvent moins de 1 Mo, pour 2 Mo permis).
  static const dish = PhotoPickSettings(maxSide: 1600, quality: 85);

  /// Une photo de profil : le serveur la réduit de toute façon à
  /// 256 × 256 px, inutile d'envoyer plus de 512 px de côté.
  static const profile = PhotoPickSettings(maxSide: 512, quality: 80);

  final double maxSide;
  final int quality;
}

/// Ouvre la galerie ou l'appareil photo. C'est une interface : l'app
/// utilise [ImagePickerPhotoPicker], les tests une fausse galerie.
abstract interface class PhotoPicker {
  /// La photo choisie, réduite selon [settings], ou `null` si
  /// l'utilisateur a renoncé.
  Future<PickedPhoto?> pick(
    PhotoSource source, {
    PhotoPickSettings settings = PhotoPickSettings.dish,
  });
}

/// La vraie galerie, grâce au paquet image_picker (sélecteur de photos
/// d'Android, fenêtre de choix de fichier sur le web).
class ImagePickerPhotoPicker implements PhotoPicker {
  ImagePickerPhotoPicker([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<PickedPhoto?> pick(
    PhotoSource source, {
    PhotoPickSettings settings = PhotoPickSettings.dish,
  }) async {
    final file = await _picker.pickImage(
      source: switch (source) {
        PhotoSource.gallery => ImageSource.gallery,
        PhotoSource.camera => ImageSource.camera,
      },
      // Largeur ET hauteur bornées : une photo en hauteur est réduite
      // elle aussi (avec la seule largeur, elle garderait toute sa hauteur).
      maxWidth: settings.maxSide,
      maxHeight: settings.maxSide,
      // Recompression JPEG : à 80-85 %, la différence ne se voit pas à
      // l'écran, mais le fichier pèse plusieurs fois moins.
      imageQuality: settings.quality,
      // Inutile de demander l'accès à toute la photothèque (iOS).
      requestFullMetadata: false,
    );
    if (file == null) {
      return null;
    }
    return PickedPhoto(await file.readAsBytes());
  }
}

final photoPickerProvider = Provider<PhotoPicker>(
  (ref) => ImagePickerPhotoPicker(),
);
