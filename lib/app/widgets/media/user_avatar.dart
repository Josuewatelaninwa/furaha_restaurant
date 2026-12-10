import 'package:furaha_restaurant/app/theme/avatar_colors.dart';
import 'package:furaha_restaurant/app/widgets/media/network_photo.dart';
import 'package:material_ui/material_ui.dart';

/// L'avatar rond d'un membre du personnel : sa photo de profil si l'API en
/// donne une, sinon ses initiales sur une couleur du thème.
///
/// L'API ne gère pas encore de photo de profil (DEMANDE AU BACKEND n° 3) :
/// [imageUrl] est prêt pour le jour où elle en fournira une. En attendant,
/// ce sont toujours les initiales.
///
/// Le nom est déjà écrit à côté de l'avatar : le lecteur d'écran ne le
/// relit pas.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.seed,
    this.imageUrl,
    this.size = 40,
  });

  final String name;

  /// Le numéro de la personne : sa couleur reste la même partout.
  final int? seed;
  final String? imageUrl;

  /// Diamètre, en pixels logiques.
  final double size;

  /// « Neema Kahindo » → « NK » ; « Josué » → « J » ; vide → « ? ».
  ///
  /// `characters` découpe le texte en lettres telles qu'on les voit : une
  /// lettre accentuée compte pour une seule lettre.
  static String initialsOf(String name) {
    final words = [
      for (final word in name.trim().split(RegExp(r'\s+')))
        if (word.isNotEmpty) word,
    ];
    if (words.isEmpty) {
      return '?';
    }
    final first = words.first.characters.first;
    final last = words.length > 1 ? words.last.characters.first : '';
    return '$first$last'.toUpperCase();
  }

  /// Une graine stable quand on ne connaît pas le numéro de la personne :
  /// la somme des codes des lettres du nom (identique à chaque lancement).
  static int _seedOf(String name) =>
      name.codeUnits.fold(0, (sum, unit) => sum + unit);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AvatarColors.of(seed ?? _seedOf(name), theme.colorScheme);
    final initials = ColoredBox(
      color: colors.background,
      child: Center(
        // Les initiales rétrécissent si la taille du texte du téléphone est
        // très grande, au lieu de sortir du cercle.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: EdgeInsets.all(size * 0.15),
            child: Text(
              initialsOf(name),
              // Taille proportionnelle à l'avatar ; police et graisse du
              // thème (Manrope semi-gras).
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.foreground,
                fontSize: size * 0.38,
              ),
            ),
          ),
        ),
      ),
    );
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: ClipOval(
          child: imageUrl == null
              ? initials
              : NetworkPhoto(url: imageUrl, placeholder: initials),
        ),
      ),
    );
  }
}
