import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/widgets/account_button.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/app/widgets/form_dialog.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/presentation/display_mode_button.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/tables/data/tables_repository.dart';
import 'package:furaha_restaurant/features/tables/domain/restaurant_table.dart';
import 'package:furaha_restaurant/features/tables/presentation/tables_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Les tables du restaurant, côté administration : ajouter, modifier,
/// supprimer, et les QR codes (cartes à imprimer, régénération).
class TablesAdminScreen extends ConsumerWidget {
  const TablesAdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tables = ref.watch(tablesProvider);
    final mode = ref.watch(displayModeProvider(DisplayModule.tables));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tables'),
        actions: [
          IconButton(
            tooltip: 'Cartes QR à imprimer',
            icon: const Icon(Icons.qr_code_2),
            onPressed: () => context.push(AppRoutes.qrCodes(UserRole.admin)),
          ),
          const DisplayModeButton(module: DisplayModule.tables),
          const AccountButton(),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(context, ref, tables: tables.value ?? const []),
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle table'),
      ),
      body: AsyncValueView(
        value: tables,
        onRetry: () => ref.invalidate(tablesProvider),
        data: (tables) => RefreshIndicator(
          onRefresh: () =>
              runWithMessage(context, () => ref.refresh(tablesProvider.future)),
          child: tables.isEmpty
              ? const EmptyListView(
                  icon: Icons.table_restaurant_outlined,
                  message: 'Aucune table. Ajoutez la première.',
                )
              // Toucher une table ouvre son formulaire, quelle que soit la
              // présentation.
              : TablesView(
                  tables: tables,
                  mode: mode,
                  onTap: (table) =>
                      _open(context, ref, tables: tables, table: table),
                ),
        ),
      ),
    );
  }

  Future<void> _open(
    BuildContext context,
    WidgetRef ref, {
    required List<RestaurantTable> tables,
    RestaurantTable? table,
  }) async {
    // Pour une nouvelle table, on propose le numéro suivant.
    final nextNumber =
        tables.fold<int>(0, (max, t) => t.numero > max ? t.numero : max) + 1;
    final message = await showDialog<String>(
      context: context,
      builder: (_) =>
          TableFormDialog(table: table, suggestedNumber: nextNumber),
    );
    if (message != null && context.mounted) {
      ref.invalidate(tablesProvider);
      showMessage(context, message);
    }
  }
}

/// Le formulaire d'une table : numéro, places, statut ; pour une table
/// existante, la suppression et son QR code (régénérer, copier le lien).
class TableFormDialog extends ConsumerStatefulWidget {
  const TableFormDialog({super.key, this.table, this.suggestedNumber = 1});

  final RestaurantTable? table;
  final int suggestedNumber;

  @override
  ConsumerState<TableFormDialog> createState() => _TableFormState();
}

class _TableFormState extends ConsumerState<TableFormDialog> {
  late final _number = TextEditingController(
    text: '${widget.table?.numero ?? widget.suggestedNumber}',
  );
  late final _seats = TextEditingController(
    text: '${widget.table?.capacite ?? 4}',
  );
  late var _status = widget.table?.statut ?? TableStatus.libre;

  var _busy = false;
  var _errors = <String, String?>{};
  String? _error;

  @override
  void dispose() {
    _number.dispose();
    _seats.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final table = widget.table;
    final qrUrl = table?.qrUrl;
    return FormDialog(
      title: table == null ? 'Nouvelle table' : 'Table ${table.numero}',
      busy: _busy,
      error: _error,
      onSubmit: _submit,
      onDelete: table == null ? null : () => _delete(table),
      children: [
        TextField(
          controller: _number,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: 'Numéro de la table',
            errorText: _errors['numero'],
          ),
        ),
        formGap,
        TextField(
          controller: _seats,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: 'Nombre de places',
            helperText: 'De 1 à 50.',
            errorText: _errors['capacite'],
          ),
        ),
        if (table != null) ...[
          formGap,
          SegmentedButton<TableStatus>(
            segments: [
              for (final status in TableStatus.values)
                ButtonSegment(value: status, label: Text(status.label)),
            ],
            selected: {_status},
            showSelectedIcon: false,
            onSelectionChanged: _busy
                ? null
                : (selection) => setState(() => _status = selection.single),
          ),
          const SizedBox(height: 24),
          if (qrUrl != null) ...[
            FilledButton.tonalIcon(
              onPressed: _busy ? null : () => _openCard(table),
              icon: const Icon(Icons.print_outlined),
              label: const Text('Carte QR de cette table'),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _regenerate(table),
            icon: const Icon(Icons.qr_code_2),
            label: const Text('Régénérer le QR code'),
          ),
          if (qrUrl != null) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => _copy(qrUrl),
              icon: const Icon(Icons.link),
              label: const Text('Copier le lien du QR code'),
            ),
          ],
        ],
      ],
    );
  }

  Future<void> _submit() async {
    final number = int.tryParse(_number.text);
    final seats = int.tryParse(_seats.text);
    final errors = <String, String?>{
      if (number == null || number < 1)
        'numero': 'Indiquez un numéro (1 ou plus).',
      if (seats == null || seats < 1 || seats > 50)
        'capacite': 'Indiquez un nombre de places entre 1 et 50.',
    };
    if (errors.isNotEmpty || number == null || seats == null) {
      setState(() => _errors = errors);
      return;
    }
    final table = widget.table;
    await _run(() async {
      await ref
          .read(tablesRepositoryProvider)
          .save(
            id: table?.id,
            numero: number,
            capacite: seats,
            statut: table == null ? null : _status,
          );
      return table == null
          ? 'Table $number ajoutée. Touchez-la pour imprimer sa carte QR.'
          : 'Table $number modifiée.';
    });
  }

  Future<void> _delete(RestaurantTable table) async {
    final confirmed = await confirmAction(
      context,
      title: deleteQuestion('la table ${table.numero}'),
      message:
          'Son QR code ne fonctionnera plus. Une table qui a déjà des '
          'commandes ne peut pas être supprimée.',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed) {
      return;
    }
    await _run(() async {
      await ref.read(tablesRepositoryProvider).delete(table.id);
      return 'Table ${table.numero} supprimée.';
    });
  }

  Future<void> _regenerate(RestaurantTable table) async {
    final confirmed = await confirmAction(
      context,
      title: 'Régénérer le QR code$nbsp?',
      message:
          'L’ancien QR code de la table ${table.numero} ne fonctionnera '
          'plus : il faudra imprimer et poser le nouveau.',
      confirmLabel: 'Régénérer',
    );
    if (!confirmed) {
      return;
    }
    await _run(() async {
      await ref.read(tablesRepositoryProvider).regenerateQrCode(table.id);
      return 'Nouveau QR code pour la table ${table.numero}. Imprimez sa '
          'nouvelle carte et remplacez l’ancienne.';
    });
  }

  /// Ferme le formulaire et ouvre la carte QR de [table], prête à
  /// imprimer.
  void _openCard(RestaurantTable table) {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    unawaited(
      router.push(
        AppRoutes.tableQrCard(
          UserRole.admin,
          id: table.id,
          numero: table.numero,
        ),
      ),
    );
  }

  Future<void> _copy(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) {
      showMessage(context, 'Lien du QR code copié.');
    }
  }

  /// Envoie, puis ferme avec le message de réussite, ou affiche l'erreur.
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
          // Une erreur sur le statut n'a pas de champ texte : en bas.
          _error = error.fieldErrors.isEmpty
              ? error.message
              : error.fieldError('statut');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }
}
