import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/media/photo_picker.dart';
import 'package:furaha_restaurant/features/admin/data/staff_repository.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/data/auth_repository.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';

/// Qui peut changer la photo de qui, avec les mêmes règles que l'API :
/// - chacun la sienne, quel que soit son rôle (`/me/photo`) ;
/// - l'administration celle de n'importe quel compte (`/users/{id}/photo`).
bool canEditProfilePhoto({required User? me, required User account}) =>
    me != null && (me.id == account.id || me.role == UserRole.admin);

/// Change ou retire la photo de profil d'un compte, par la bonne route.
///
/// Après chaque réussite, la nouvelle fiche renvoyée par l'API remplace
/// l'ancienne partout :
/// - la personne connectée (volet « Mon compte », barre du haut…) ;
/// - la liste des comptes de l'administration, rechargée.
class ProfilePhotoActions {
  ProfilePhotoActions(this._ref);

  final Ref _ref;

  bool _isMe(User account) => _ref.read(currentUserProvider)?.id == account.id;

  /// Envoie [photo] comme nouvelle photo de [account] ; renvoie la fiche
  /// à jour (avec une nouvelle adresse `photo_url`).
  Future<User> upload(User account, PickedPhoto photo) async {
    final updated = _isMe(account)
        ? await _ref.read(authRepositoryProvider).uploadMyPhoto(photo)
        : await _ref
              .read(staffRepositoryProvider)
              .uploadPhoto(account.id, photo);
    _publish(updated);
    return updated;
  }

  /// Retire la photo de [account] : l'avatar revient aux initiales.
  Future<User> remove(User account) async {
    final updated = _isMe(account)
        ? await _ref.read(authRepositoryProvider).deleteMyPhoto()
        : await _ref.read(staffRepositoryProvider).deletePhoto(account.id);
    _publish(updated);
    return updated;
  }

  void _publish(User updated) {
    // Sans effet si ce n'est pas la personne connectée.
    _ref.read(authControllerProvider.notifier).updateUser(updated);
    _ref.invalidate(staffProvider);
  }
}

final profilePhotoActionsProvider = Provider<ProfilePhotoActions>(
  ProfilePhotoActions.new,
);
