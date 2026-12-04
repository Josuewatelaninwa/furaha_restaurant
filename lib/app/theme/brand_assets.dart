/// Les chemins des ressources graphiques de l'app, écrits une seule fois.
///
/// Pour changer une image, on remplace le fichier dans `assets/` en gardant
/// son nom ; on ne touche à ce fichier que si le chemin change. L'inventaire
/// (rôle, origine, licence de chaque fichier) est dans `assets/README.md`.
///
/// `abstract final` : cette classe ne sert qu'à ranger des constantes.
abstract final class BrandAssets {
  /// Logo provisoire de Furaha Restaurant : une assiette orange et son bord,
  /// avec un F au centre (512 × 512, fond transparent).
  static const logo = 'assets/branding/logo/furaha_logo.png';

  /// Les fichiers de la police Poppins (licence OFL), déclarés dans
  /// pubspec.yaml. L'app les utilise par le thème ; les PDF fabriqués dans
  /// l'app (cartes QR) les lisent directement.
  static const fontLight = 'assets/fonts/Poppins-Light.ttf';
  static const fontRegular = 'assets/fonts/Poppins-Regular.ttf';
  static const fontMedium = 'assets/fonts/Poppins-Medium.ttf';
  static const fontBold = 'assets/fonts/Poppins-Bold.ttf';
}
