import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/widgets/account_button.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/app/widgets/form_dialog.dart';
import 'package:furaha_restaurant/app/widgets/status_pill.dart';
import 'package:furaha_restaurant/core/clock.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/presentation/display_mode_button.dart';
import 'package:furaha_restaurant/features/affichage/presentation/layouts.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/reservations/application/reservations_controller.dart';
import 'package:furaha_restaurant/features/reservations/data/reservations_repository.dart';
import 'package:furaha_restaurant/features/reservations/domain/reservation.dart';
import 'package:furaha_restaurant/features/reservations/presentation/reservation_forms.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Les réservations de tables (onglet des espaces Service en salle et
/// Administration) : demandes reçues par QR code à confirmer, réservations
/// saisies par le personnel, arrivée des clients.
///
/// Par défaut : les réservations du jour, tous statuts. Les filtres
/// choisissent un autre jour (ou toutes les dates) et des statuts.
class ReservationsScreen extends ConsumerStatefulWidget {
  const ReservationsScreen({super.key, this.showPending = false});

  /// Ouvre directement les demandes à confirmer, toutes dates (bouton
  /// « Voir » d'une notification).
  final bool showPending;

  @override
  ConsumerState<ReservationsScreen> createState() => _ReservationsScreenState();
}

class _ReservationsScreenState extends ConsumerState<ReservationsScreen> {
  /// Le jour affiché (jour du restaurant) ; `null` : toutes les dates.
  DateTime? _day;

  /// Les statuts affichés ; vide : tous.
  var _statuses = <ReservationStatus>{};

  /// Réservations en cours d'envoi (leurs boutons sont désactivés).
  final _busy = <int>{};

  @override
  void initState() {
    super.initState();
    if (widget.showPending) {
      _showPending();
    } else {
      _day = restaurantToday(ref.read(clockProvider)());
    }
  }

  @override
  void didUpdateWidget(ReservationsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showPending && !oldWidget.showPending) {
      _showPending();
    }
  }

  void _showPending() {
    _day = null;
    _statuses = {ReservationStatus.demandee};
  }

  bool get _isPendingView =>
      _day == null &&
      _statuses.length == 1 &&
      _statuses.contains(ReservationStatus.demandee);

  @override
  Widget build(BuildContext context) {
    final provider = reservationsProvider(_filter);
    final reservations = ref.watch(provider);
    final pending = ref.watch(pendingReservationsCountProvider).value ?? 0;
    final now =
        ref.watch(tickingNowProvider).value ?? ref.watch(clockProvider)();
    final mode = ref.watch(displayModeProvider(DisplayModule.reservations));

    Widget cardOf(Reservation reservation, {bool showDay = false}) =>
        ReservationCard(
          reservation: reservation,
          now: now,
          showDay: showDay,
          busy: _busy.contains(reservation.id),
          onConfirm: () => _confirm(reservation),
          onCancel: () => _cancel(reservation),
          onHonor: () => _honor(reservation),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Réservations'),
        actions: const [
          DisplayModeButton(module: DisplayModule.reservations),
          AccountButton(),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(104),
          child: _Filters(
            day: _day,
            statuses: _statuses,
            pending: pending,
            now: now,
            onDay: (day) => setState(() => _day = day),
            onStatuses: (statuses) => setState(() => _statuses = statuses),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle réservation'),
      ),
      body: AsyncValueView(
        value: reservations,
        onRetry: () => ref.invalidate(provider),
        data: (reservations) {
          // Des demandes attendent ailleurs (autre jour, statut masqué) :
          // un rappel, pour que la pastille de l'onglet ait toujours une
          // explication à l'écran.
          final hiddenPending = pending > 0 && !_isPendingView
              ? _PendingHint(
                  count: pending,
                  onShow: () => setState(_showPending),
                )
              : null;
          return RefreshIndicator(
            onRefresh: () => runWithMessage(context, () {
              ref.invalidate(pendingReservationsCountProvider);
              return ref.refresh(provider.future);
            }),
            // Tirer vers le bas actualise aussi depuis une colonne du kanban.
            notificationPredicate: (notification) =>
                notification.metrics.axis == Axis.vertical,
            child: reservations.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    children: [
                      ?hiddenPending,
                      const SizedBox(height: 48),
                      MessageView(
                        icon: Icons.event_available_outlined,
                        message: _emptyMessage(now),
                      ),
                    ],
                  )
                : switch (mode) {
                    DisplayMode.kanban => Column(
                      children: [
                        if (hiddenPending != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                            child: hiddenPending,
                          ),
                        Expanded(
                          child: KanbanBoard(
                            columns: [
                              for (final status
                                  in _statuses.isEmpty
                                      ? ReservationStatus.values
                                      : [
                                          for (final status
                                              in ReservationStatus.values)
                                            if (_statuses.contains(status))
                                              status,
                                        ])
                                KanbanColumnData(
                                  title: status.filterLabel,
                                  emptyMessage: 'Aucune réservation.',
                                  children: [
                                    for (final reservation in reservations)
                                      if (reservation.statut == status)
                                        cardOf(
                                          reservation,
                                          showDay: _day == null,
                                        ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    _ => ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      // En bas, la place du bouton « Nouvelle réservation ».
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      children: [
                        if (hiddenPending != null) ...[
                          hiddenPending,
                          const SizedBox(height: 8),
                        ],
                        for (final (day, group) in _byDay(reservations)) ...[
                          // Un seul jour affiché : son nom est déjà dans le
                          // filtre.
                          if (_day == null) _DayHeader(day: day, now: now),
                          if (mode == DisplayMode.list)
                            for (final (index, reservation)
                                in group.indexed) ...[
                              if (index > 0) const Divider(height: 1),
                              ReservationListTile(
                                reservation: reservation,
                                now: now,
                                busy: _busy.contains(reservation.id),
                                onConfirm: () => _confirm(reservation),
                                onCancel: () => _cancel(reservation),
                                onHonor: () => _honor(reservation),
                              ),
                            ]
                          else
                            for (final reservation in group)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: cardOf(reservation),
                              ),
                        ],
                      ],
                    ),
                  },
          );
        },
      ),
    );
  }

  String _emptyMessage(DateTime now) {
    final day = _day;
    final when = day == null
        ? ''
        : ' ${reservationDayLabel(day, now: now, inSentence: true)}';
    if (_isPendingView) {
      return 'Aucune demande à confirmer.';
    }
    if (_statuses.isEmpty) {
      return 'Aucune réservation$when.';
    }
    return 'Aucune réservation$when pour ces statuts.';
  }

  /// Les réservations rangées par jour du restaurant, dans l'ordre reçu
  /// (l'API les trie déjà de la plus proche à la plus lointaine).
  static List<(DateTime, List<Reservation>)> _byDay(
    List<Reservation> reservations,
  ) {
    final groups = <(DateTime, List<Reservation>)>[];
    for (final reservation in reservations) {
      final day = restaurantToday(reservation.dateHeure);
      if (groups.isNotEmpty && groups.last.$1 == day) {
        groups.last.$2.add(reservation);
      } else {
        groups.add((day, [reservation]));
      }
    }
    return groups;
  }

  ReservationsFilter get _filter =>
      reservationsFilter(day: _day, statuses: _statuses);

  /// Après une action réussie sur ce téléphone : la liste affichée prend
  /// la réservation renvoyée par l'API, sans tout recharger (le message
  /// temps réel de la même action ne la mettra pas en double). La pastille
  /// et les tables prises d'un jour sont relues.
  void _applyChange(Reservation updated) {
    ref.read(reservationsProvider(_filter).notifier).apply(updated);
    ref
      ..invalidate(pendingReservationsCountProvider)
      ..invalidate(dayBookingsProvider);
  }

  /// Après un échec (409 : un collègue a déjà confirmé ou annulé) : tout
  /// est relu, pour afficher le vrai état.
  void _reload() {
    ref
      ..invalidate(reservationsProvider)
      ..invalidate(pendingReservationsCountProvider)
      ..invalidate(dayBookingsProvider);
  }

  Future<void> _create() async {
    final created = await showDialog<Reservation>(
      context: context,
      builder: (_) => const NewReservationDialog(),
    );
    if (created == null || !mounted) {
      return;
    }
    _applyChange(created);
    showMessage(
      context,
      created.statut == ReservationStatus.confirmee
          ? 'Réservation confirmée : ${created.nomClient}, '
                '${created.tableLabel.toLowerCase()}, ${created.whenLabel}.'
          : 'Réservation enregistrée, à confirmer : ${created.summary}.',
    );
  }

  Future<void> _confirm(Reservation reservation) async {
    final confirmed = await showDialog<Reservation>(
      context: context,
      builder: (_) => ConfirmReservationDialog(reservation: reservation),
    );
    if (confirmed == null || !mounted) {
      return;
    }
    _applyChange(confirmed);
    showMessage(
      context,
      'Réservation de ${confirmed.nomClient} confirmée, '
      '${confirmed.tableLabel.toLowerCase()}.',
    );
  }

  Future<void> _cancel(Reservation reservation) async {
    final confirmed = await confirmAction(
      context,
      title: 'Annuler la réservation$nbsp?',
      message:
          '${reservation.summary}. La table redevient libre sur ce créneau. '
          'Pensez à prévenir le client.',
      confirmLabel: 'Annuler la réservation',
      cancelLabel: 'Garder',
    );
    if (!confirmed) {
      return;
    }
    await _run(
      reservation,
      () => ref.read(reservationsRepositoryProvider).cancel(reservation.id),
      (cancelled) => showMessage(
        context,
        'Réservation de ${cancelled.nomClient} annulée.',
      ),
    );
  }

  Future<void> _honor(Reservation reservation) async {
    final role = ref.read(currentUserProvider)?.role;
    await _run(
      reservation,
      () => ref.read(reservationsRepositoryProvider).honor(reservation.id),
      (honored) {
        final router = GoRouter.of(context);
        // Le serveur peut enchaîner sur la commande de la table.
        final takeOrder =
            role == UserRole.serveur &&
                honored.tableId != null &&
                honored.tableNumero != null
            ? AppRoutes.newTableOrder(
                UserRole.serveur,
                tableId: honored.tableId!,
                numero: honored.tableNumero!,
              )
            : null;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Arrivée de ${honored.nomClient} notée.'),
              persist: false,
              action: takeOrder == null
                  ? null
                  : SnackBarAction(
                      label: 'Prendre la commande',
                      onPressed: () => unawaited(router.push(takeOrder)),
                    ),
            ),
          );
      },
    );
  }

  /// Envoie une action, puis affiche la réussite ou le message de l'API
  /// (409 : un collègue a déjà annulé ou confirmé la réservation).
  Future<void> _run(
    Reservation reservation,
    Future<Reservation> Function() action,
    void Function(Reservation updated) onDone,
  ) async {
    setState(() => _busy.add(reservation.id));
    try {
      final updated = await action();
      if (mounted) {
        _applyChange(updated);
        onDone(updated);
      }
    } on ApiException catch (error) {
      if (mounted) {
        showMessage(context, error.message);
        _reload();
      }
    } finally {
      if (mounted) {
        setState(() => _busy.remove(reservation.id));
      }
    }
  }
}

/// Les filtres, sous le titre : le jour (‹ jour ›, ou toutes les dates),
/// puis les statuts (plusieurs à la fois ; aucun = tous).
class _Filters extends StatelessWidget {
  const _Filters({
    required this.day,
    required this.statuses,
    required this.pending,
    required this.now,
    required this.onDay,
    required this.onStatuses,
  });

  final DateTime? day;
  final Set<ReservationStatus> statuses;

  /// Nombre de demandes à confirmer (toutes dates), sur leur puce.
  final int pending;
  final DateTime now;
  final ValueChanged<DateTime?> onDay;
  final ValueChanged<Set<ReservationStatus>> onStatuses;

  @override
  Widget build(BuildContext context) {
    final day = this.day;
    final today = restaurantToday(now);
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Jour précédent',
                icon: const Icon(Icons.chevron_left),
                onPressed: day == null
                    ? null
                    : () => onDay(day.subtract(const Duration(days: 1))),
              ),
              ActionChip(
                avatar: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text(
                  day == null
                      ? 'Choisir un jour'
                      : reservationDayLabel(day, now: now),
                ),
                tooltip: 'Choisir le jour affiché',
                onPressed: () => _pickDay(context, day ?? today, today),
              ),
              IconButton(
                tooltip: 'Jour suivant',
                icon: const Icon(Icons.chevron_right),
                onPressed: day == null
                    ? null
                    : () => onDay(day.add(const Duration(days: 1))),
              ),
              const SizedBox(width: 4),
              FilterChip(
                label: const Text('Toutes les dates'),
                selected: day == null,
                onSelected: (all) => onDay(all ? null : today),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              for (final status in ReservationStatus.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(
                      status == ReservationStatus.demandee && pending > 0
                          ? '${status.filterLabel} ($pending)'
                          : status.filterLabel,
                    ),
                    selected: statuses.contains(status),
                    onSelected: (selected) => onStatuses(
                      selected
                          ? {...statuses, status}
                          : ({...statuses}..remove(status)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pickDay(
    BuildContext context,
    DateTime initial,
    DateTime today,
  ) async {
    final first = DateTime(today.year - 1, today.month, today.day);
    // Le backend refuse les réservations à plus de 60 jours.
    final last = DateTime(today.year, today.month, today.day + 60);
    var shown = DateTime(initial.year, initial.month, initial.day);
    if (shown.isBefore(first)) {
      shown = first;
    } else if (shown.isAfter(last)) {
      shown = last;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: shown,
      firstDate: first,
      lastDate: last,
      helpText: 'Réservations du',
    );
    if (picked != null) {
      onDay(DateTime.utc(picked.year, picked.month, picked.day));
    }
  }
}

/// « 2 demandes à confirmer » : un rappel quand elles ne sont pas
/// affichées, avec un bouton pour les voir.
class _PendingHint extends StatelessWidget {
  const _PendingHint({required this.count, required this.onShow});

  final int count;
  final VoidCallback onShow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.primaryContainer,
      child: ListTile(
        leading: Icon(
          Icons.pending_actions_outlined,
          color: theme.colorScheme.onPrimaryContainer,
        ),
        title: Text(
          count == 1 ? '1 demande à confirmer' : '$count demandes à confirmer',
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
        subtitle: Text(
          'Toutes dates confondues',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
        trailing: TextButton(
          onPressed: onShow,
          style: TextButton.styleFrom(
            foregroundColor: theme.colorScheme.onPrimaryContainer,
          ),
          child: const Text('Voir'),
        ),
      ),
    );
  }
}

/// Le titre d'un jour : « Aujourd’hui », « Demain », « Hier » ou
/// « Sam. 20 déc. ».
class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.day, required this.now});

  /// Le jour, à l'heure du restaurant (minuit, en UTC).
  final DateTime day;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
      child: Semantics(
        header: true,
        child: Text(
          reservationDayLabel(day, now: now),
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// « Aujourd’hui », « Demain », « Hier », ou le jour en court avec une
/// majuscule (« Sam. 20 déc. ») ; [day] est un jour du restaurant. Avec
/// [inSentence] : « aujourd’hui », « demain », « hier », « le sam. 20 déc. ».
String reservationDayLabel(
  DateTime day, {
  required DateTime now,
  bool inSentence = false,
}) {
  final shown = DateTime.utc(day.year, day.month, day.day);
  final label = switch (shown.difference(restaurantToday(now)).inDays) {
    0 => 'aujourd’hui',
    1 => 'demain',
    -1 => 'hier',
    _ => inSentence ? 'le ${formatDay(shown)}' : formatDay(shown),
  };
  return inSentence ? label : label[0].toUpperCase() + label.substring(1);
}

/// Les boutons d'une réservation selon son statut : « Annuler », puis
/// « Confirmer » (demande) ou « Client arrivé » (confirmée).
class _ReservationActions extends StatelessWidget {
  const _ReservationActions({
    required this.status,
    required this.busy,
    required this.onConfirm,
    required this.onCancel,
    required this.onHonor,
  });

  final ReservationStatus status;
  final bool busy;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final VoidCallback onHonor;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton(
          onPressed: busy ? null : onCancel,
          child: const Text('Annuler'),
        ),
        if (status == ReservationStatus.demandee)
          FilledButton(
            onPressed: busy ? null : onConfirm,
            child: const Text('Confirmer'),
          )
        else
          FilledButton(
            onPressed: busy ? null : onHonor,
            child: const Text('Client arrivé'),
          ),
      ],
    );
  }
}

/// La carte d'une réservation, avec les actions permises par son statut
/// (présentations « Cartes » et « Kanban »).
class ReservationCard extends StatelessWidget {
  const ReservationCard({
    super.key,
    required this.reservation,
    required this.now,
    required this.onConfirm,
    required this.onCancel,
    required this.onHonor,
    this.busy = false,
    this.showDay = false,
  });

  final Reservation reservation;
  final DateTime now;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final VoidCallback onHonor;
  final bool busy;

  /// Affiche aussi le jour (kanban sur toutes les dates : pas de titres de
  /// jour).
  final bool showDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final status = reservation.statut;
    final note = reservation.note;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showDay)
              Text(
                reservationDayLabel(
                  restaurantToday(reservation.dateHeure),
                  now: now,
                ),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatTime(reservation.dateHeure),
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reservation.nomClient,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        '${reservation.guestsLabel} · '
                        '${reservation.tableLabel}',
                        style: secondary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ReservationStatusPill(status),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.phone_outlined,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(reservation.telephone, style: secondary)),
                _CopyPhoneButton(reservation: reservation),
              ],
            ),
            if (note != null && note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(quoted(note), style: theme.textTheme.bodyMedium),
              ),
            Text(
              reservation.origine.label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (reservation.isLate(now)) _LateNotice(),
            if (status.isActive) ...[
              const SizedBox(height: 12),
              _ReservationActions(
                status: status,
                busy: busy,
                onConfirm: onConfirm,
                onCancel: onCancel,
                onHonor: onHonor,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Une ligne compacte (présentation « Liste ») : les mêmes informations
/// essentielles et les mêmes boutons, dans un menu « ⋮ ».
class ReservationListTile extends StatelessWidget {
  const ReservationListTile({
    super.key,
    required this.reservation,
    required this.now,
    required this.onConfirm,
    required this.onCancel,
    required this.onHonor,
    this.busy = false,
  });

  final Reservation reservation;
  final DateTime now;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final VoidCallback onHonor;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = reservation.statut;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Text(
        formatTime(reservation.dateHeure),
        style: theme.textTheme.titleMedium,
      ),
      title: Text(
        reservation.nomClient,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        [
          reservation.guestsLabel,
          reservation.tableLabel,
          reservation.telephone,
          if (reservation.isLate(now)) 'heure dépassée',
        ].join(' · '),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ReservationStatusPill(status),
          if (status.isActive)
            PopupMenuButton<VoidCallback>(
              tooltip: 'Actions sur la réservation',
              enabled: !busy,
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                if (status == ReservationStatus.demandee)
                  PopupMenuItem(
                    value: onConfirm,
                    child: const Text('Confirmer'),
                  )
                else
                  PopupMenuItem(
                    value: onHonor,
                    child: const Text('Client arrivé'),
                  ),
                PopupMenuItem(value: onCancel, child: const Text('Annuler')),
              ],
            ),
        ],
      ),
    );
  }
}

/// « Heure dépassée » : le client est en retard, ou n'est jamais venu.
class _LateNotice extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        'Heure dépassée : le client est-il arrivé$nbsp?',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.error,
        ),
      ),
    );
  }
}

/// Copie le téléphone du client (pour l'appeler ou lui écrire).
class _CopyPhoneButton extends StatelessWidget {
  const _CopyPhoneButton({required this.reservation});

  final Reservation reservation;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Copier le numéro',
      icon: const Icon(Icons.copy_outlined, size: 20),
      onPressed: () async {
        await Clipboard.setData(ClipboardData(text: reservation.telephone));
        if (context.mounted) {
          showMessage(context, 'Numéro de ${reservation.nomClient} copié.');
        }
      },
    );
  }
}
