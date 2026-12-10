import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/theme/status_palette.dart';
import 'package:furaha_restaurant/app/widgets/account_button.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:furaha_restaurant/app/widgets/form_dialog.dart';
import 'package:furaha_restaurant/app/widgets/media/user_avatar.dart';
import 'package:furaha_restaurant/app/widgets/status_pill.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/admin/data/staff_repository.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/presentation/display_mode_button.dart';
import 'package:furaha_restaurant/features/affichage/presentation/layouts.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/profil/presentation/profile_photo_editor.dart';
import 'package:material_ui/material_ui.dart';

/// Les comptes du personnel : créer, modifier (rôle, activation, mot de
/// passe), supprimer.
///
/// Trois présentations : liste (d'origine), cartes ou tableau. Toucher un
/// compte ouvre son formulaire dans toutes les présentations.
class StaffScreen extends ConsumerStatefulWidget {
  const StaffScreen({super.key});

  @override
  ConsumerState<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends ConsumerState<StaffScreen> {
  /// Le rôle affiché (`null` : tous les comptes).
  UserRole? _role;

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider);
    final provider = staffProvider(_role);
    final staff = ref.watch(provider);
    final mode = ref.watch(displayModeProvider(DisplayModule.staff));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Comptes'),
        actions: const [
          DisplayModeButton(module: DisplayModule.staff),
          AccountButton(),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                for (final role in <UserRole?>[null, ...UserRole.values])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(role?.spaceLabel ?? 'Tous'),
                      selected: role == _role,
                      onSelected: (_) => setState(() => _role = role),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(),
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: const Text('Nouveau compte'),
      ),
      body: AsyncValueView(
        value: staff,
        onRetry: () => ref.invalidate(provider),
        data: (staff) => RefreshIndicator(
          onRefresh: () =>
              runWithMessage(context, () => ref.refresh(provider.future)),
          child: staff.isEmpty
              ? const EmptyListView(
                  icon: Icons.group_outlined,
                  message: 'Aucun compte dans cette liste.',
                )
              : StaffView(
                  staff: staff,
                  mode: mode,
                  meId: me?.id,
                  onOpen: (user) => _open(user: user, isMe: user.id == me?.id),
                ),
        ),
      ),
    );
  }

  Future<void> _open({User? user, bool isMe = false}) async {
    final message = await showDialog<String>(
      context: context,
      builder: (_) => StaffFormDialog(user: user, isMe: isMe),
    );
    if (message != null && mounted) {
      ref.invalidate(staffProvider);
      showMessage(context, message);
    }
  }
}

/// Les comptes dans la présentation [mode].
class StaffView extends StatelessWidget {
  const StaffView({
    super.key,
    required this.staff,
    required this.mode,
    required this.onOpen,
    this.meId,
  });

  final List<User> staff;
  final DisplayMode mode;
  final ValueChanged<User> onOpen;

  /// Le numéro du compte connecté, marqué « (vous) ».
  final int? meId;

  /// En bas, de la place pour le bouton flottant.
  static const _padding = EdgeInsets.fromLTRB(16, 8, 16, 96);

  String _nameOf(User user) =>
      user.id == meId ? '${user.name} (vous)' : user.name;

  @override
  Widget build(BuildContext context) {
    if (mode == DisplayMode.table) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _padding,
        children: [
          WideTable(
            table: DataTable(
              showCheckboxColumn: false,
              columns: const [
                DataColumn(label: Text('Nom')),
                DataColumn(label: Text('E-mail')),
                DataColumn(label: Text('Espace')),
                DataColumn(label: Text('État')),
              ],
              rows: [
                for (final user in staff)
                  DataRow(
                    onSelectChanged: (_) => onOpen(user),
                    cells: [
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            UserAvatar(
                              name: user.name,
                              seed: user.id,
                              imageUrl: user.photoUrl,
                              size: 32,
                            ),
                            const SizedBox(width: 12),
                            Text(_nameOf(user)),
                          ],
                        ),
                      ),
                      DataCell(Text(user.email)),
                      DataCell(Text(user.role.spaceLabel)),
                      DataCell(
                        user.actif
                            ? const Text('Actif')
                            : const _DisabledPill(),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      );
    }
    final cards = mode == DisplayMode.cards;
    return GroupedCollection(
      layout: cards ? CollectionLayout.cards : CollectionLayout.list,
      padding: _padding,
      groups: [
        CollectionGroup(
          children: [
            for (final user in staff)
              cards
                  ? _StaffCard(
                      user: user,
                      name: _nameOf(user),
                      onTap: () => onOpen(user),
                    )
                  : ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: UserAvatar(
                        name: user.name,
                        seed: user.id,
                        imageUrl: user.photoUrl,
                      ),
                      title: Text(_nameOf(user)),
                      subtitle: Text('${user.email}\n${user.role.spaceLabel}'),
                      isThreeLine: true,
                      trailing: user.actif ? null : const _DisabledPill(),
                      onTap: () => onOpen(user),
                    ),
          ],
        ),
      ],
    );
  }
}

/// Un compte en carte : grand avatar, nom, e-mail, espace et état.
class _StaffCard extends StatelessWidget {
  const _StaffCard({
    required this.user,
    required this.name,
    required this.onTap,
  });

  final User user;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              UserAvatar(
                name: user.name,
                seed: user.id,
                imageUrl: user.photoUrl,
                size: 56,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: theme.textTheme.titleMedium),
                    Text(
                      user.email,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        KickerLabel(user.role.spaceLabel),
                        if (!user.actif) const _DisabledPill(),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

/// À droite de l'avatar, dans le formulaire d'un compte.
class _PhotoHint extends StatelessWidget {
  const _PhotoHint();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Photo de profil', style: theme.textTheme.titleSmall),
        Text(
          'Enregistrée dès qu’elle est choisie. JPG, PNG ou WebP.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// La pastille « Désactivé » d'un compte qui ne peut plus se connecter.
class _DisabledPill extends StatelessWidget {
  const _DisabledPill();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return StatusPill(
      label: 'Désactivé',
      colors: StatusColors(scheme.errorContainer, scheme.onErrorContainer),
    );
  }
}

/// Le formulaire d'un compte. Pour son propre compte, l'administrateur ne
/// peut ni changer son rôle, ni se désactiver, ni se supprimer : il
/// perdrait l'accès à l'administration.
class StaffFormDialog extends ConsumerStatefulWidget {
  const StaffFormDialog({super.key, this.user, this.isMe = false});

  final User? user;
  final bool isMe;

  @override
  ConsumerState<StaffFormDialog> createState() => _StaffFormState();
}

class _StaffFormState extends ConsumerState<StaffFormDialog> {
  late final _name = TextEditingController(text: widget.user?.name);
  late final _email = TextEditingController(text: widget.user?.email);
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  late var _role = widget.user?.role ?? UserRole.serveur;
  late var _active = widget.user?.actif ?? true;

  var _busy = false;
  var _errors = <String, String?>{};
  String? _error;

  bool get _isNew => widget.user == null;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locked = widget.isMe;
    return FormDialog(
      title: _isNew ? 'Nouveau compte' : 'Modifier le compte',
      busy: _busy,
      error: _error,
      onSubmit: _submit,
      onDelete: _isNew || locked ? null : _delete,
      children: [
        // La photo de profil s'envoie à part, tout de suite (POST ou
        // DELETE /users/{id}/photo ; /me/photo pour son propre compte) :
        // le bouton « Enregistrer » ne concerne que les champs ci-dessous.
        if (widget.user case final user?) ...[
          ProfilePhotoEditor(
            account: user,
            avatarSize: 64,
            details: const _PhotoHint(),
          ),
          formGap,
        ],
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: 'Nom complet',
            errorText: _errors['name'],
          ),
        ),
        formGap,
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: 'Adresse e-mail',
            errorText: _errors['email'],
          ),
        ),
        formGap,
        DropdownButtonFormField<UserRole>(
          initialValue: _role,
          items: [
            for (final role in UserRole.values)
              DropdownMenuItem(value: role, child: Text(role.spaceLabel)),
          ],
          onChanged: locked || _busy
              ? null
              : (role) => setState(() => _role = role ?? _role),
          decoration: InputDecoration(
            labelText: 'Rôle',
            helperText: locked
                ? 'Vous ne pouvez pas changer votre propre rôle.'
                : null,
            errorText: _errors['role'],
          ),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Compte actif'),
          subtitle: Text(
            locked
                ? 'Vous ne pouvez pas désactiver votre propre compte.'
                : 'Un compte désactivé ne peut plus se connecter.',
          ),
          value: _active,
          onChanged: locked || _busy
              ? null
              : (value) => setState(() => _active = value),
        ),
        formGap,
        TextField(
          controller: _password,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: _isNew
                ? 'Mot de passe'
                : 'Nouveau mot de passe (facultatif)',
            helperText: '8 caractères au moins.',
            errorText: _errors['password'],
          ),
        ),
        formGap,
        TextField(
          controller: _confirmation,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: 'Confirmation du mot de passe',
            errorText: _errors['password_confirmation'],
          ),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    final password = _password.text;
    final changePassword = _isNew || password.isNotEmpty;
    // Vérifications locales, avant tout envoi (l'API vérifie aussi).
    final errors = <String, String?>{
      if (name.isEmpty) 'name': 'Indiquez le nom.',
      if (!email.contains('@')) 'email': 'Indiquez une adresse e-mail valide.',
      if (changePassword && password.length < 8)
        'password': 'Le mot de passe doit contenir au moins 8 caractères.',
      if (changePassword && password != _confirmation.text)
        'password_confirmation': 'Les deux mots de passe sont différents.',
    };
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    setState(() {
      _busy = true;
      _errors = {};
      _error = null;
    });
    try {
      final saved = await ref
          .read(staffRepositoryProvider)
          .save(
            StaffAccountInput(
              name: name,
              email: email,
              role: _role,
              actif: _active,
              password: changePassword ? password : null,
              passwordConfirmation: changePassword ? _confirmation.text : null,
            ),
            id: widget.user?.id,
          );
      if (mounted) {
        Navigator.of(context).pop(
          _isNew
              ? 'Compte de ${saved.name} créé. Communiquez-lui son mot de '
                    'passe en personne.'
              : 'Compte de ${saved.name} modifié.',
        );
      }
    } on ApiException catch (error) {
      _showError(error);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _delete() async {
    final user = widget.user!;
    final confirmed = await confirmAction(
      context,
      title: deleteQuestion('le compte de ${user.name}'),
      message:
          'La personne ne pourra plus se connecter. Pour une absence, '
          'désactivez plutôt le compte.',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(staffRepositoryProvider).delete(user.id);
      if (mounted) {
        Navigator.of(context).pop('Compte de ${user.name} supprimé.');
      }
    } on ApiException catch (error) {
      _showError(error);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// Erreurs sous les champs pour une 422, en bas sinon.
  void _showError(ApiException error) {
    if (!mounted) {
      return;
    }
    setState(() {
      _errors = {
        for (final field in error.fieldErrors.keys)
          field: error.fieldError(field),
      };
      _error = error.fieldErrors.isEmpty ? error.message : null;
    });
  }
}
