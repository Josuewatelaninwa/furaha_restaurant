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

/// Ouvre la galerie ou l'appareil photo. C'est une interface : l'app
/// utilise [ImagePickerPhotoPicker], les tests une fausse galerie.
abstract interface class PhotoPicker {
  /// La photo choisie, ou `null` si l'utilisateur a renoncé.
  Future<PickedPhoto?> pick(PhotoSource source);
}

/// La vraie galerie, grâce au paquet image_picker (sélecteur de photos
/// d'Android, fenêtre de choix de fichier sur le web).
class ImagePickerPhotoPicker implements PhotoPicker {
  ImagePickerPhotoPicker([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// Plus grand côté conservé : assez net pour un écran, et bien plus léger
  /// qu'une photo d'appareil (souvent moins de 1 Mo, pour 2 Mo permis).
  static const maxSide = 1600.0;

  @override
  Future<PickedPhoto?> pick(PhotoSource source) async {
    final file = await _picker.pickImage(
      source: switch (source) {
        PhotoSource.gallery => ImageSource.gallery,
        PhotoSource.camera => ImageSource.camera,
      },
      maxWidth: maxSide,
      maxHeight: maxSide,
      // Recompression JPEG à 85 % : la différence ne se voit pas à l'écran.
      imageQuality: 85,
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
