import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/widgets/form_dialog.dart';
import 'package:furaha_restaurant/app/widgets/media/image_placeholder.dart';
import 'package:furaha_restaurant/app/widgets/media/photo_viewer_screen.dart';
import 'package:furaha_restaurant/core/format/amount_input.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/media/photo_picker.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/menu/data/menu_repository.dart';
import 'package:furaha_restaurant/features/menu/domain/menu.dart';
import 'package:furaha_restaurant/features/menu/presentation/widgets/menu_images.dart';
import 'package:material_ui/material_ui.dart';

/// Ouvre le formulaire d'un plat ([item] `null` : nouveau plat). Renvoie le
/// message à afficher après un enregistrement, ou `null` si on annule.
Future<String?> showMenuItemForm(
  BuildContext context, {
  MenuItem? item,
  required List<Category> categories,
}) => showDialog<String>(
  context: context,
  builder: (_) => MenuItemFormDialog(item: item, categories: categories),
);

/// Ouvre le formulaire d'une catégorie ([category] `null` : nouvelle).
Future<String?> showCategoryForm(BuildContext context, {Category? category}) =>
    showDialog<String>(
      context: context,
      builder: (_) => CategoryFormDialog(category: category),
    );

/// Le formulaire d'un plat : photo, nom, description, prix, catégorie,
/// disponibilité ; et « Supprimer » pour un plat existant.
class MenuItemFormDialog extends ConsumerStatefulWidget {
  const MenuItemFormDialog({super.key, this.item, required this.categories});

  final MenuItem? item;
  final List<Category> categories;

  @override
  ConsumerState<MenuItemFormDialog> createState() => _MenuItemFormState();
}

class _MenuItemFormState extends ConsumerState<MenuItemFormDialog> {
  late final _name = TextEditingController(text: widget.item?.nom);
  late final _description = TextEditingController(
    text: widget.item?.description,
  );
  late final _price = TextEditingController(
    text: widget.item == null ? '' : amountForInput(widget.item!.prix),
  );
  late int? _categoryId =
      widget.item?.category?.id ??
      (widget.categories.isEmpty ? null : widget.categories.first.id);
  late var _available = widget.item?.disponible ?? true;

  /// La nouvelle photo choisie, envoyée à l'enregistrement (`null` : on
  /// garde la photo actuelle, s'il y en a une).
  PickedPhoto? _photo;

  /// Le plat tel que l'API le connaît : il change quand on retire sa
  /// photo, sans fermer le formulaire.
  late MenuItem? _item = widget.item;

  /// Vrai pendant le retrait de la photo.
  var _removingPhoto = false;

  var _busy = false;
  var _errors = <String, String?>{};
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    super.dispose();
  }

  bool get _isNew => widget.item == null;

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: _isNew ? 'Nouveau plat' : 'Modifier le plat',
      busy: _busy,
      error: _error,
      onSubmit: _submit,
      onDelete: _isNew ? null : _delete,
      children: [
        _PhotoField(
          item: _item,
          picked: _photo,
          error: _errors['image'],
          enabled: !_busy && !_removingPhoto,
          removing: _removingPhoto,
          onPick: _pickPhoto,
          onClear: () => setState(() {
            _photo = null;
            _errors = {..._errors, 'image': null};
          }),
          onRemove: _removePhoto,
        ),
        formGap,
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Nom du plat',
            errorText: _errors['nom'],
          ),
        ),
        formGap,
        TextField(
          controller: _description,
          minLines: 1,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Description (facultatif)',
            errorText: _errors['description'],
          ),
        ),
        formGap,
        TextField(
          controller: _price,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Prix',
            hintText: 'Par exemple ${amountExample()}',
            suffixText: restaurantSettings.currency.symbol,
            errorText: _errors['prix'],
          ),
        ),
        formGap,
        DropdownButtonFormField<int>(
          initialValue: _categoryId,
          items: [
            for (final category in widget.categories)
              DropdownMenuItem(value: category.id, child: Text(category.nom)),
          ],
          onChanged: _busy
              ? null
              : (value) => setState(() => _categoryId = value),
          decoration: InputDecoration(
            labelText: 'Catégorie',
            errorText: _errors['category_id'],
          ),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Disponible'),
          subtitle: const Text('Éteint : le plat est signalé comme épuisé.'),
          value: _available,
          onChanged: _busy
              ? null
              : (value) => setState(() => _available = value),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final price = parseAmountInCents(_price.text);
    final categoryId = _categoryId;
    // Vérifications locales, avant tout envoi (l'API vérifie aussi).
    final errors = <String, String?>{
      if (name.isEmpty) 'nom': 'Indiquez le nom du plat.',
      if (price == null)
        'prix': 'Indiquez un prix valide, par exemple ${amountExample()}.',
      if (categoryId == null) 'category_id': 'Choisissez une catégorie.',
    };
    if (errors.isNotEmpty || price == null || categoryId == null) {
      setState(() => _errors = errors);
      return;
    }
    final description = _description.text.trim();
    await _run(() async {
      await ref
          .read(menuRepositoryProvider)
          .saveMenuItem(
            MenuItemInput(
              categoryId: categoryId,
              nom: name,
              description: description.isEmpty ? null : description,
              priceInCents: price,
              disponible: _available,
            ),
            id: widget.item?.id,
            photo: _photo,
          );
      return _isNew ? '$name est ajouté au menu.' : '$name est modifié.';
    });
  }

  /// Ouvre la galerie ou l'appareil photo, puis vérifie la photo choisie
  /// avec les règles du serveur (format, 2 Mo au plus).
  Future<void> _pickPhoto(PhotoSource source) async {
    final PickedPhoto? photo;
    try {
      photo = await ref.read(photoPickerProvider).pick(source);
    } on Exception {
      if (mounted) {
        setState(
          () => _errors = {
            ..._errors,
            'image':
                'Impossible d’ouvrir les photos. Vérifiez que l’application '
                'a le droit d’y accéder, puis réessayez.',
          },
        );
      }
      return;
    }
    if (photo == null || !mounted) {
      // L'utilisateur a renoncé : rien ne change.
      return;
    }
    final problem = MenuPhotoRules.problemWith(photo);
    setState(() {
      _errors = {..._errors, 'image': problem};
      if (problem == null) {
        _photo = photo;
      }
    });
  }

  /// « Retirer la photo » : après confirmation, la photo est supprimée
  /// tout de suite par l'API (DELETE /menu-items/{id}/image), sans attendre
  /// « Enregistrer ». Le menu derrière le formulaire est rechargé.
  Future<void> _removePhoto() async {
    final item = _item;
    if (item == null) {
      return;
    }
    final confirmed = await confirmAction(
      context,
      title: 'Retirer la photo$nbsp?',
      message:
          '${item.nom} s’affichera sans photo dans le menu. Vous pourrez en '
          'choisir une autre plus tard.',
      confirmLabel: 'Retirer la photo',
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() {
      _removingPhoto = true;
      _errors = {..._errors, 'image': null};
    });
    try {
      final updated = await ref
          .read(menuRepositoryProvider)
          .removeMenuItemImage(item.id);
      if (mounted) {
        setState(() => _item = updated);
        ref.invalidate(menuProvider);
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _errors = {
            ..._errors,
            'image': error.fieldError('image') ?? error.message,
          };
        });
      }
    } finally {
      if (mounted) {
        setState(() => _removingPhoto = false);
      }
    }
  }

  Future<void> _delete() async {
    final item = widget.item!;
    final confirmed = await confirmAction(
      context,
      title: deleteQuestion(quoted(item.nom)),
      message:
          'Le plat disparaîtra du menu. S’il figure déjà dans une commande, '
          'rendez-le plutôt indisponible.',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed) {
      return;
    }
    await _run(() async {
      await ref.read(menuRepositoryProvider).deleteMenuItem(item.id);
      return '${item.nom} est supprimé du menu.';
    });
  }

  /// Envoie, puis ferme avec le message de réussite, ou affiche l'erreur :
  /// sous les champs pour une 422, en bas sinon (409, réseau…).
  Future<void> _run(Future<String> Function() action) async {
    setState(() {
      _busy = true;
      _errors = {};
      _error = null;
    });
    try {
      final message = await action();
      if (mounted) {
        Navigator.of(context).pop(message);
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _errors = {
            for (final field in error.fieldErrors.keys)
              field: error.fieldError(field),
          };
          _error = error.fieldErrors.isEmpty ? error.message : null;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }
}

/// La photo du plat dans son formulaire : un aperçu, et les boutons pour
/// en choisir une (galerie), en prendre une (appareil photo, sur
/// téléphone) ou retirer la photo actuelle.
///
/// Une nouvelle photo part avec « Enregistrer » ; le retrait, lui, est
/// immédiat, après confirmation.
class _PhotoField extends StatelessWidget {
  const _PhotoField({
    required this.item,
    required this.picked,
    required this.error,
    required this.enabled,
    required this.removing,
    required this.onPick,
    required this.onClear,
    required this.onRemove,
  });

  /// Le plat modifié (`null` : nouveau plat).
  final MenuItem? item;
  final PickedPhoto? picked;
  final String? error;
  final bool enabled;

  /// Vrai pendant le retrait de la photo.
  final bool removing;
  final ValueChanged<PhotoSource> onPick;
  final VoidCallback onClear;
  final VoidCallback onRemove;

  static const _size = 88.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final picked = this.picked;
    final item = this.item;
    final current = item?.imageUrl;
    final hasCurrent = current != null && current.isNotEmpty;

    final Widget preview;
    final String hint;
    if (picked != null) {
      final pixelRatio = MediaQuery.devicePixelRatioOf(context);
      preview = Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(
            picked.bytes,
            fit: BoxFit.cover,
            cacheWidth: (_size * 1.5 * pixelRatio).ceil(),
            excludeFromSemantics: true,
          ),
          Material(
            type: MaterialType.transparency,
            child: Tooltip(
              message: 'Agrandir la nouvelle photo',
              child: InkWell(
                onTap: () => showPhotoViewer(
                  context,
                  image: MemoryImage(picked.bytes),
                  title: 'Nouvelle photo',
                ),
              ),
            ),
          ),
        ],
      );
      hint =
          'Nouvelle photo (${picked.format?.label ?? '?'}, '
          '${formatFileSize(picked.sizeInBytes)}), envoyée à '
          'l’enregistrement.';
    } else if (item != null && hasCurrent) {
      preview = DishPhoto(item: item);
      hint = removing
          ? 'Retrait de la photo…'
          : 'Pour remplacer la photo, choisissez-en une autre.';
    } else {
      preview = const ImagePlaceholder(icon: dishPlaceholderIcon);
      hint = 'JPG, PNG ou WebP, 2${nbsp}Mo au plus.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Photo du plat', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox.square(dimension: _size, child: preview),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(hint, style: secondary)),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton.icon(
              onPressed: enabled ? () => onPick(PhotoSource.gallery) : null,
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(
                picked != null || hasCurrent
                    ? 'Changer de photo'
                    : 'Choisir une photo',
              ),
            ),
            // Sur le web, l'appareil photo n'est pas proposé : un ordinateur
            // n'en a souvent pas, et la galerie suffit.
            if (!kIsWeb)
              OutlinedButton.icon(
                onPressed: enabled ? () => onPick(PhotoSource.camera) : null,
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Prendre une photo'),
              ),
            if (picked != null)
              TextButton(
                onPressed: enabled ? onClear : null,
                child: const Text('Annuler ce choix'),
              )
            else if (item != null && hasCurrent)
              TextButton.icon(
                onPressed: enabled ? onRemove : null,
                icon: const Icon(Icons.hide_image_outlined),
                label: const Text('Retirer la photo'),
              ),
          ],
        ),
        if (error case final error?) ...[
          const SizedBox(height: 4),
          Text(
            error,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
      ],
    );
  }
}

/// Le formulaire d'une catégorie : son nom ; et « Supprimer » pour une
/// catégorie existante (refusé par l'API si elle contient des plats).
class CategoryFormDialog extends ConsumerStatefulWidget {
  const CategoryFormDialog({super.key, this.category});

  final Category? category;

  @override
  ConsumerState<CategoryFormDialog> createState() => _CategoryFormState();
}

class _CategoryFormState extends ConsumerState<CategoryFormDialog> {
  late final _name = TextEditingController(text: widget.category?.nom);
  var _busy = false;
  String? _nameError;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.category;
    return FormDialog(
      title: category == null ? 'Nouvelle catégorie' : 'Modifier la catégorie',
      busy: _busy,
      error: _error,
      onSubmit: _submit,
      onDelete: category == null ? null : () => _delete(category),
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Nom de la catégorie',
            hintText: 'Par exemple Boissons',
            errorText: _nameError,
          ),
          onSubmitted: (_) => _submit(),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Indiquez le nom de la catégorie.');
      return;
    }
    await _run(() async {
      await ref
          .read(menuRepositoryProvider)
          .saveCategory(name, id: widget.category?.id);
      return widget.category == null
          ? 'Catégorie ${quoted(name)} ajoutée.'
          : 'Catégorie ${quoted(name)} modifiée.';
    });
  }

  Future<void> _delete(Category category) async {
    final confirmed = await confirmAction(
      context,
      title: deleteQuestion('la catégorie ${quoted(category.nom)}'),
      message: 'Seule une catégorie sans plat peut être supprimée.',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed) {
      return;
    }
    await _run(() async {
      await ref.read(menuRepositoryProvider).deleteCategory(category.id);
      return 'Catégorie ${quoted(category.nom)} supprimée.';
    });
  }

  Future<void> _run(Future<String> Function() action) async {
    setState(() {
      _busy = true;
      _nameError = null;
      _error = null;
    });
    try {
      final message = await action();
      if (mounted) {
        Navigator.of(context).pop(message);
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _nameError = error.fieldError('nom');
          _error = _nameError == null ? error.message : null;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }
}
