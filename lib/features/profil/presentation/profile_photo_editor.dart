import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/widgets/form_dialog.dart';
import 'package:furaha_restaurant/app/widgets/media/user_avatar.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/media/photo_picker.dart';
import 'package:furaha_restaurant/core/media/photo_upload.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/profil/application/profile_photo.dart';
import 'package:material_ui/material_ui.dart';

/// L'avatar d'un compte, avec les boutons pour changer ou retirer sa photo
/// de profil : « Choisir une photo » (galerie), « Prendre une photo »
/// (appareil photo, pas sur le web) et « Retirer la photo ».
///
/// Les boutons n'apparaissent que si la personne connectée a le droit de
/// changer cette photo (la sienne, ou n'importe laquelle pour
/// l'administration : voir [canEditProfilePhoto]). Sinon, seul l'avatar
/// est affiché.
///
/// La photo est réduite sur le téléphone (512 px de côté, JPEG à 80 % :
/// [PhotoPickSettings.profile]) et vérifiée avant l'envoi (format, 2 Mo).
/// Une fois envoyée, elle s'affiche aussitôt, ici et dans toute l'app.
class ProfilePhotoEditor extends ConsumerStatefulWidget {
  const ProfilePhotoEditor({
    super.key,
    required this.account,
    this.details,
    this.avatarSize = 56,
  });

  final User account;

  /// Ce qui s'affiche à droite de l'avatar (nom et e-mail, par exemple).
  final Widget? details;

  final double avatarSize;

  @override
  ConsumerState<ProfilePhotoEditor> createState() => _ProfilePhotoEditorState();
}

class _ProfilePhotoEditorState extends ConsumerState<ProfilePhotoEditor> {
  /// La fiche renvoyée par l'API après le dernier changement de photo.
  User? _updated;

  /// La photo envoyée, affichée en attendant la copie du serveur, et
  /// l'adresse que le serveur lui a donnée.
  Uint8List? _preview;
  String? _previewUrl;

  bool _busy = false;
  String? _error;
  String? _status;

  /// La fiche la plus récente : celle de l'API si elle concerne bien ce
  /// compte, sinon celle reçue du parent.
  User get _account {
    final updated = _updated;
    return updated != null && updated.id == widget.account.id
        ? updated
        : widget.account;
  }

  @override
  void didUpdateWidget(ProfilePhotoEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.account.id != widget.account.id) {
      _updated = null;
      _preview = null;
      _previewUrl = null;
      _error = null;
      _status = null;
    }
  }

  Future<void> _pick(PhotoSource source) async {
    setState(() {
      _error = null;
      _status = null;
    });
    final PickedPhoto? picked;
    try {
      picked = await ref
          .read(photoPickerProvider)
          .pick(source, settings: PhotoPickSettings.profile);
    } on Exception {
      if (mounted) {
        setState(
          () => _error =
              'Impossible d’ouvrir les photos. Vérifiez que l’application '
              'a le droit d’y accéder, puis réessayez.',
        );
      }
      return;
    }
    if (picked == null || !mounted) {
      // La personne a renoncé : rien ne change.
      return;
    }
    final photo = picked;
    // Vérifiée ici pour expliquer tout de suite ce qui ne va pas, sans
    // attendre la réponse du serveur.
    final problem = PhotoUploadRules.problemWith(photo);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    await _run(
      () => ref.read(profilePhotoActionsProvider).upload(_account, photo),
      success: 'Photo enregistrée.',
      preview: photo.bytes,
    );
  }

  Future<void> _remove() async {
    setState(() {
      _error = null;
      _status = null;
    });
    final confirmed = await confirmAction(
      context,
      title: 'Retirer la photo$nbsp?',
      message: 'L’avatar affichera de nouveau les initiales.',
      confirmLabel: 'Retirer',
    );
    if (!confirmed || !mounted) {
      return;
    }
    await _run(
      () => ref.read(profilePhotoActionsProvider).remove(_account),
      success: 'Photo retirée.',
    );
  }

  /// Lance l'envoi ou le retrait, et affiche le résultat sous les boutons.
  Future<void> _run(
    Future<User> Function() action, {
    required String success,
    Uint8List? preview,
  }) async {
    setState(() => _busy = true);
    try {
      final updated = await action();
      if (!mounted) {
        return;
      }
      setState(() {
        _updated = updated;
        _preview = preview;
        _previewUrl = preview == null ? null : updated.photoUrl;
        _status = success;
      });
    } on ApiException catch (error) {
      if (mounted) {
        // 422 : le message du serveur sur la photo (format, poids, image
        // illisible…). Sinon son message général (« Accès interdit. ») ou
        // celui de l'app pour une coupure réseau.
        setState(() => _error = error.fieldError('photo') ?? error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final account = _account;
    final canEdit = canEditProfilePhoto(
      me: ref.watch(currentUserProvider),
      account: account,
    );
    final hasPhoto = account.photoUrl != null;
    final avatar = SizedBox.square(
      dimension: widget.avatarSize,
      child: Stack(
        fit: StackFit.expand,
        children: [
          UserAvatar(
            name: account.name,
            seed: account.id,
            imageUrl: account.photoUrl,
            // La photo choisie, tant que l'adresse est celle de l'envoi.
            previewBytes: _previewUrl != null && _previewUrl == account.photoUrl
                ? _preview
                : null,
            size: widget.avatarSize,
          ),
          if (_busy)
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.colorScheme.surface.withValues(alpha: 0.6),
              ),
              child: const Center(
                child: SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 3),
                ),
              ),
            ),
        ],
      ),
    );
    final details = widget.details;
    final message = _error ?? (_busy ? 'Envoi en cours…' : _status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            avatar,
            if (details != null) ...[
              const SizedBox(width: 16),
              Expanded(child: details),
            ],
          ],
        ),
        if (canEdit) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () => unawaited(_pick(PhotoSource.gallery)),
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(
                  hasPhoto ? 'Changer la photo' : 'Choisir une photo',
                ),
              ),
              // Le navigateur n'ouvre pas l'appareil photo de façon fiable :
              // la galerie suffit sur le web.
              if (!kIsWeb)
                TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () => unawaited(_pick(PhotoSource.camera)),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Prendre une photo'),
                ),
              if (hasPhoto)
                TextButton.icon(
                  onPressed: _busy ? null : () => unawaited(_remove()),
                  icon: const Icon(Icons.hide_image_outlined),
                  label: const Text('Retirer la photo'),
                ),
            ],
          ),
          if (message != null)
            Semantics(
              liveRegion: true,
              child: Text(
                message,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: _error != null
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ],
    );
  }
}
