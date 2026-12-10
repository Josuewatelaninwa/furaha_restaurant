import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/app/widgets/form_dialog.dart';
import 'package:furaha_restaurant/app/widgets/quantity_stepper.dart';
import 'package:furaha_restaurant/core/clock.dart';
import 'package:furaha_restaurant/core/format/api_date.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/reservations/data/reservations_repository.dart';
import 'package:furaha_restaurant/features/reservations/domain/reservation.dart';
import 'package:furaha_restaurant/features/tables/data/tables_repository.dart';
import 'package:furaha_restaurant/features/tables/domain/restaurant_table.dart';
import 'package:material_ui/material_ui.dart';

/// Nombre de personnes autorisé par le backend.
const minGuests = 1;
const maxGuests = 20;

/// Les erreurs d'une requête refusée : sous les champs pour une 422, en bas
/// du formulaire sinon (409 table déjà réservée, réseau…).
({Map<String, String?> fields, String? general}) _errorsOf(
  ApiException error,
) => (
  fields: {
    for (final field in error.fieldErrors.keys) field: error.fieldError(field),
  },
  general: error.fieldErrors.isEmpty ? error.message : null,
);

/// Les tables d'un créneau : toutes les tables, et celles déjà prises par
/// une réservation confirmée ou honorée (id de la table → réservation).
/// `null` pendant le chargement.
({List<RestaurantTable> tables, Map<int, Reservation> booked})? _slotTables(
  WidgetRef ref, {
  required DateTime start,
  int? ignoredId,
}) {
  final tables = ref.watch(tablesProvider).value;
  final bookings = ref
      .watch(dayBookingsProvider(apiDate(restaurantWallTime(start))))
      .value;
  if (tables == null || bookings == null) {
    return null;
  }
  return (
    tables: tables,
    booked: bookedTables(
      bookings,
      start: start,
      end: start.add(slotDuration(bookings)),
      ignoredId: ignoredId,
    ),
  );
}

/// Les choix de la liste des tables : les tables prises sur le créneau sont
/// grisées (on ne peut pas les choisir) et disent jusqu'à quand.
List<DropdownMenuItem<int?>> _tableItems(
  List<RestaurantTable> tables,
  Map<int, Reservation> booked, {
  required int guests,
}) => [
  for (final table in tables)
    DropdownMenuItem(
      value: table.id,
      enabled: !booked.containsKey(table.id),
      child: Text(
        tableChoiceLabel(table, guests: guests, bookedBy: booked[table.id]),
        style: booked.containsKey(table.id)
            ? const TextStyle(decoration: TextDecoration.lineThrough)
            : null,
      ),
    ),
];

/// Le formulaire « Nouvelle réservation » (POST /reservations). Ferme avec
/// la réservation créée.
///
/// Sans table, la réservation est « à confirmer » ; avec une table libre
/// sur le créneau, elle est confirmée tout de suite.
class NewReservationDialog extends ConsumerStatefulWidget {
  const NewReservationDialog({super.key});

  @override
  ConsumerState<NewReservationDialog> createState() =>
      _NewReservationDialogState();
}

class _NewReservationDialogState extends ConsumerState<NewReservationDialog> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _note = TextEditingController();

  /// Le jour et l'heure choisis, à l'heure du restaurant.
  late DateTime _day;
  late TimeOfDay _time;
  var _guests = 2;
  int? _tableId;

  var _busy = false;
  var _errors = <String, String?>{};
  String? _error;

  @override
  void initState() {
    super.initState();
    final start = suggestedReservationWallTime(ref.read(clockProvider)());
    _day = DateTime.utc(start.year, start.month, start.day);
    _time = TimeOfDay(hour: start.hour, minute: start.minute);
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _note.dispose();
    super.dispose();
  }

  /// L'instant choisi (jour et heure du restaurant).
  DateTime get _start => restaurantSettings.timeZone.instantAt(
    DateTime.utc(_day.year, _day.month, _day.day, _time.hour, _time.minute),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final slot = _slotTables(ref, start: _start);
    final whenError = _errors['date_heure'];
    final guestsError = _errors['nombre_personnes'];
    // Une table choisie puis prise sur le nouveau créneau n'est plus
    // proposée : on revient à « À attribuer plus tard ».
    final tableId = slot != null && slot.booked.containsKey(_tableId)
        ? null
        : _tableId;
    return FormDialog(
      title: 'Nouvelle réservation',
      busy: _busy,
      error: _error,
      onSubmit: () => _submit(tableId),
      children: [
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          inputFormatters: [LengthLimitingTextInputFormatter(100)],
          decoration: InputDecoration(
            labelText: 'Nom du client',
            errorText: _errors['nom_client'],
          ),
        ),
        formGap,
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-.() ]')),
            LengthLimitingTextInputFormatter(30),
          ],
          decoration: InputDecoration(
            labelText: 'Téléphone',
            hintText: 'Par exemple +243 990 000 111',
            errorText: _errors['telephone'],
          ),
        ),
        formGap,
        Row(
          children: [
            Expanded(
              child: _PickerField(
                label: 'Date',
                value: formatDay(_day),
                icon: Icons.calendar_today_outlined,
                hasError: whenError != null,
                onTap: _busy ? null : _pickDay,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _PickerField(
                label: 'Heure',
                value: _timeLabel(_time),
                icon: Icons.schedule,
                hasError: whenError != null,
                onTap: _busy ? null : _pickTime,
              ),
            ),
          ],
        ),
        if (whenError != null) _FieldError(whenError),
        formGap,
        Row(
          children: [
            Expanded(
              child: Text(
                'Nombre de personnes',
                style: theme.textTheme.bodyLarge,
              ),
            ),
            QuantityStepper(
              label: 'une personne',
              quantity: _guests,
              onDecrement: _busy || _guests <= minGuests
                  ? null
                  : () => setState(() => _guests--),
              onIncrement: _busy || _guests >= maxGuests
                  ? null
                  : () => setState(() => _guests++),
            ),
          ],
        ),
        if (guestsError != null) _FieldError(guestsError),
        formGap,
        DropdownButtonFormField<int?>(
          // La clé change avec le créneau : la liste repart de la table
          // encore valable.
          key: ValueKey(('tables', tableId, slot == null)),
          initialValue: tableId,
          isExpanded: true,
          items: [
            const DropdownMenuItem(
              value: null,
              child: Text('À attribuer plus tard'),
            ),
            if (slot != null)
              ..._tableItems(slot.tables, slot.booked, guests: _guests),
          ],
          onChanged: _busy ? null : (value) => setState(() => _tableId = value),
          decoration: InputDecoration(
            labelText: 'Table',
            helperText: slot == null
                ? 'Recherche des tables libres…'
                : 'Avec une table, la réservation est confirmée tout de '
                      'suite. Les tables déjà réservées sur ce créneau sont '
                      'barrées.',
            helperMaxLines: 3,
            errorText: _errors['restaurant_table_id'],
          ),
        ),
        formGap,
        TextField(
          controller: _note,
          inputFormatters: [LengthLimitingTextInputFormatter(255)],
          maxLines: 2,
          minLines: 1,
          decoration: InputDecoration(
            labelText: 'Note (facultatif)',
            hintText: 'Anniversaire, chaise bébé…',
            errorText: _errors['note'],
          ),
        ),
      ],
    );
  }

  Future<void> _pickDay() async {
    final today = restaurantToday(ref.read(clockProvider)());
    final first = DateTime(today.year, today.month, today.day);
    final last = first.add(const Duration(days: 60));
    var initial = DateTime(_day.year, _day.month, _day.day);
    if (initial.isBefore(first)) {
      initial = first;
    } else if (initial.isAfter(last)) {
      initial = last;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: 'Date de la réservation',
    );
    if (picked != null && mounted) {
      setState(
        () => _day = DateTime.utc(picked.year, picked.month, picked.day),
      );
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: 'Heure d’arrivée',
      // Heures sur 24 h, comme partout dans l'app (« 19:30 »).
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() => _time = picked);
    }
  }

  /// Vérifie le formulaire avant tout envoi : un formulaire invalide n'est
  /// jamais envoyé, les erreurs s'affichent sous les champs.
  Future<void> _submit(int? tableId) async {
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    final digits = RegExp(r'\d').allMatches(phone).length;
    final start = _start;
    final errors = <String, String?>{
      if (name.isEmpty) 'nom_client': 'Indiquez le nom de la réservation.',
      if (digits < 6 || digits > 15)
        'telephone': 'Indiquez un numéro de 6 à 15 chiffres.',
      if (!start.isAfter(ref.read(clockProvider)()))
        'date_heure': 'Choisissez une heure à venir.',
    };
    if (errors.isNotEmpty) {
      setState(() {
        _errors = errors;
        _error = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _errors = {};
      _error = null;
    });
    try {
      final reservation = await ref
          .read(reservationsRepositoryProvider)
          .create(
            ReservationDraft(
              nomClient: name,
              telephone: phone,
              dateHeure: start,
              nombrePersonnes: _guests,
              note: _note.text.trim(),
              tableId: tableId,
            ),
          );
      if (mounted) {
        Navigator.of(context).pop(reservation);
      }
    } on ApiException catch (error) {
      if (mounted) {
        final errors = _errorsOf(error);
        setState(() {
          _errors = errors.fields;
          _error = errors.general;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }
}

/// Le formulaire « Confirmer la réservation » : choisir une table libre sur
/// le créneau (PATCH /reservations/{id}/confirm). Ferme avec la réservation
/// confirmée.
class ConfirmReservationDialog extends ConsumerStatefulWidget {
  const ConfirmReservationDialog({super.key, required this.reservation});

  final Reservation reservation;

  @override
  ConsumerState<ConfirmReservationDialog> createState() =>
      _ConfirmReservationDialogState();
}

class _ConfirmReservationDialogState
    extends ConsumerState<ConfirmReservationDialog> {
  /// La table choisie à la main ; sinon, celle que l'app propose.
  int? _chosen;

  var _busy = false;
  String? _tableError;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final reservation = widget.reservation;
    final theme = Theme.of(context);
    final slot = _slotTables(
      ref,
      start: reservation.dateHeure,
      ignoredId: reservation.id,
    );
    final failure =
        ref.watch(tablesProvider).error ??
        ref
            .watch(
              dayBookingsProvider(
                apiDate(restaurantWallTime(reservation.dateHeure)),
              ),
            )
            .error;
    final selected = slot == null ? null : _selected(slot);
    final noFreeTable =
        slot != null && slot.tables.every(slot.booked.containsKey);
    return FormDialog(
      title: 'Confirmer la réservation',
      submitLabel: 'Confirmer',
      busy: _busy || slot == null,
      error: _error,
      onSubmit: () => _submit(selected),
      children: [
        Text(reservation.summary, style: theme.textTheme.bodyLarge),
        if (reservation.note case final note? when note.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            quoted(note),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        formGap,
        if (failure != null)
          MessageView(
            icon: Icons.cloud_off_outlined,
            message: errorMessageOf(failure),
            actionLabel: 'Réessayer',
            onAction: () => ref
              ..invalidate(tablesProvider)
              ..invalidate(dayBookingsProvider),
          )
        else if (slot == null)
          const LinearProgressIndicator()
        else
          DropdownButtonFormField<int?>(
            initialValue: selected,
            isExpanded: true,
            hint: const Text('Aucune table libre'),
            items: _tableItems(
              slot.tables,
              slot.booked,
              guests: reservation.nombrePersonnes,
            ),
            onChanged: _busy
                ? null
                : (value) => setState(() => _chosen = value),
            decoration: InputDecoration(
              labelText: 'Table libre',
              helperText: noFreeTable
                  ? 'Toutes les tables sont réservées sur ce créneau.'
                  : 'Proposée : la plus petite table libre assez grande. '
                        'Les tables déjà réservées sont barrées.',
              helperMaxLines: 3,
              errorText: _tableError,
            ),
          ),
      ],
    );
  }

  int? _selected(
    ({List<RestaurantTable> tables, Map<int, Reservation> booked}) slot,
  ) =>
      _chosen ??
      bestTableFor(
        slot.tables,
        widget.reservation.nombrePersonnes,
        booked: slot.booked.keys.toSet(),
      )?.id;

  Future<void> _submit(int? tableId) async {
    if (tableId == null) {
      setState(() => _tableError = 'Choisissez une table libre.');
      return;
    }
    setState(() {
      _busy = true;
      _tableError = null;
      _error = null;
    });
    try {
      final confirmed = await ref
          .read(reservationsRepositoryProvider)
          .confirm(widget.reservation.id, tableId: tableId);
      if (mounted) {
        Navigator.of(context).pop(confirmed);
      }
    } on ApiException catch (error) {
      // 409 : table réservée entre-temps sur ce créneau, ou réservation
      // annulée par un collègue. Le message de l'API le dit.
      if (mounted) {
        final errors = _errorsOf(error);
        setState(() {
          _tableError = errors.fields['restaurant_table_id'];
          _error = errors.general;
        });
        ref.invalidate(dayBookingsProvider);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }
}

/// « 19:30 ».
String _timeLabel(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';

/// Un message d'erreur sous une ligne du formulaire.
class _FieldError extends StatelessWidget {
  const _FieldError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        message,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.error,
        ),
      ),
    );
  }
}

/// Un champ qui ouvre un sélecteur (date, heure) au toucher.
class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.hasError = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onTap;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: Icon(icon, size: 20),
          enabled: onTap != null,
          // Le message d'erreur s'affiche une seule fois, sous la ligne.
          enabledBorder: hasError
              ? OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: theme.colorScheme.error),
                )
              : null,
        ),
        child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}
