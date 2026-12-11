import 'package:furaha_restaurant/core/format/api_date.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';
import 'package:furaha_restaurant/features/tables/domain/restaurant_table.dart';

/// Où en est une réservation. Les transitions sont celles du backend
/// (app/Enums/ReservationStatus.php) : une demande se confirme ou s'annule,
/// une réservation confirmée est honorée (le client est venu) ou annulée ;
/// « annulée » et « honorée » ne changent plus.
enum ReservationStatus {
  demandee('demandee', 'À confirmer', 'À confirmer'),
  confirmee('confirmee', 'Confirmée', 'Confirmées'),
  honoree('honoree', 'Honorée', 'Honorées'),
  annulee('annulee', 'Annulée', 'Annulées');

  const ReservationStatus(this.apiValue, this.label, this.filterLabel);

  final String apiValue;

  /// Sur la pastille d'une réservation : « Confirmée ».
  final String label;

  /// Sur la puce du filtre : « Confirmées ».
  final String filterLabel;

  static ReservationStatus fromApi(String value) {
    for (final status in values) {
      if (status.apiValue == value) {
        return status;
      }
    }
    throw FormatException('Statut de réservation inconnu : $value');
  }

  /// Vrai tant que la réservation attend encore une action du personnel.
  bool get isActive => this == demandee || this == confirmee;
}

/// Qui a créé la réservation.
enum ReservationOrigin {
  qr('qr', 'Demandée par QR code'),
  personnel('personnel', 'Saisie par le personnel');

  const ReservationOrigin(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static ReservationOrigin fromApi(String value) {
    for (final origin in values) {
      if (origin.apiValue == value) {
        return origin;
      }
    }
    throw FormatException('Origine de réservation inconnue : $value');
  }
}

/// Une réservation de table.
class Reservation {
  const Reservation({
    required this.id,
    required this.nomClient,
    required this.telephone,
    required this.dateHeure,
    required this.finPrevue,
    required this.nombrePersonnes,
    required this.statut,
    required this.origine,
    this.note,
    this.tableId,
    this.tableNumero,
    this.createdAt,
  });

  /// Lit `{id, nom_client, telephone, date_heure, fin_prevue,
  /// nombre_personnes, note, statut, origine, table, created_at}`.
  factory Reservation.fromJson(Map<String, dynamic> json) {
    final table = json.optionalMap('table');
    return Reservation(
      id: json.requireInt('id'),
      nomClient: json.requireString('nom_client'),
      telephone: json.requireString('telephone'),
      dateHeure: json.requireDate('date_heure'),
      finPrevue: json.requireDate('fin_prevue'),
      nombrePersonnes: json.requireInt('nombre_personnes'),
      note: json.optionalString('note'),
      statut: ReservationStatus.fromApi(json.requireString('statut')),
      origine: ReservationOrigin.fromApi(json.requireString('origine')),
      tableId: table?.requireInt('id'),
      tableNumero: table?.requireInt('numero'),
      createdAt: json.optionalDate('created_at'),
    );
  }

  final int id;
  final String nomClient;
  final String telephone;

  /// Début du créneau (un instant : à afficher à l'heure du restaurant).
  final DateTime dateHeure;

  /// Fin prévue du créneau (début + durée réglée sur le serveur).
  final DateTime finPrevue;
  final int nombrePersonnes;
  final String? note;
  final ReservationStatus statut;
  final ReservationOrigin origine;

  /// La table attribuée ; `null` tant qu'aucune ne l'est.
  final int? tableId;
  final int? tableNumero;
  final DateTime? createdAt;

  /// « 1 personne », « 4 personnes ».
  String get guestsLabel =>
      nombrePersonnes == 1 ? '1 personne' : '$nombrePersonnes personnes';

  /// « Table 4 », ou « Table à attribuer ».
  String get tableLabel =>
      tableNumero == null ? 'Table à attribuer' : 'Table $tableNumero';

  /// « sam. 20 déc. à 19:30 », à l'heure du restaurant.
  String get whenLabel =>
      '${formatDay(restaurantWallTime(dateHeure))} à ${formatTime(dateHeure)}';

  /// « Awa Mukendi, 4 personnes, sam. 20 déc. à 19:30 ».
  String get summary => '$nomClient, $guestsLabel, $whenLabel';

  /// Vrai si l'heure de la réservation est passée depuis plus d'un quart
  /// d'heure alors qu'elle attend encore une action (client en retard, ou
  /// jamais venu).
  bool isLate(DateTime now) =>
      statut.isActive &&
      now.isAfter(dateHeure.add(const Duration(minutes: 15)));
}

/// Les filtres de la liste : un jour du restaurant (`null` : toutes les
/// dates) et des statuts (vide : tous). Un « record » Dart : deux filtres
/// identiques sont égaux, ce qui en fait une bonne clé pour Riverpod.
typedef ReservationsFilter = ({String? date, String? statuses});

/// Construit un filtre : [day] est un jour du restaurant (seuls l'année, le
/// mois et le jour comptent).
ReservationsFilter reservationsFilter({
  DateTime? day,
  Set<ReservationStatus> statuses = const {},
}) => (
  date: day == null ? null : apiDate(day),
  statuses: statuses.isEmpty
      ? null
      : [
          for (final status in ReservationStatus.values)
            if (statuses.contains(status)) status.apiValue,
        ].join(','),
);

/// Les paramètres de GET /reservations pour [filter] :
/// `date=AAAA-MM-JJ` et `statut=demandee,confirmee`.
Map<String, Object> reservationsQuery(ReservationsFilter filter) => {
  'date': ?filter.date,
  'statut': ?filter.statuses,
};

/// Vrai si [reservation] a sa place dans une liste filtrée par [filter] :
/// même jour du restaurant, et un des statuts demandés (s'il y en a).
bool matchesReservationsFilter(
  Reservation reservation,
  ReservationsFilter filter,
) {
  final date = filter.date;
  if (date != null &&
      apiDate(restaurantWallTime(reservation.dateHeure)) != date) {
    return false;
  }
  final statuses = filter.statuses;
  return statuses == null ||
      statuses.split(',').contains(reservation.statut.apiValue);
}

/// L'ordre de GET /reservations : par date et heure, puis par numéro.
int compareReservations(Reservation a, Reservation b) {
  final byTime = a.dateHeure.compareTo(b.dateHeure);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}

/// [list] mise à jour avec [reservation], nouvelle ou modifiée (message
/// temps réel, ou réponse de l'API après une action) :
/// - déjà dans la liste : remplacée, jamais en double ;
/// - elle correspond au [filter] : ajoutée, à sa place dans l'ordre ;
/// - elle n'y correspond plus (par exemple une demande confirmée, dans la
///   liste « À confirmer ») : retirée.
List<Reservation> mergeReservation(
  List<Reservation> list,
  Reservation reservation,
  ReservationsFilter filter,
) {
  final others = [
    for (final item in list)
      if (item.id != reservation.id) item,
  ];
  if (!matchesReservationsFilter(reservation, filter)) {
    return others;
  }
  return [...others, reservation]..sort(compareReservations);
}

/// Le jour du restaurant à l'instant [now] (minuit, en UTC) : le filtre
/// par défaut de la liste.
DateTime restaurantToday(DateTime now) {
  final wall = restaurantWallTime(now);
  return DateTime.utc(wall.year, wall.month, wall.day);
}

/// Durée d'un créneau, réglée sur le serveur (2 h par défaut) : lue sur
/// une réservation existante, sinon 2 h.
Duration slotDuration(Iterable<Reservation> known) {
  for (final reservation in known) {
    final duration = reservation.finPrevue.difference(reservation.dateHeure);
    if (duration > Duration.zero) {
      return duration;
    }
  }
  return const Duration(hours: 2);
}

/// Les tables déjà prises sur le créneau [start]–[end] : numéro de table
/// (id) → la réservation qui la bloque.
///
/// Même règle que le backend (ReservationService::ensureTableIsFree) :
/// seules les réservations confirmées ou honorées bloquent leur table, et
/// deux créneaux qui se touchent (l'un finit quand l'autre commence) ne se
/// gênent pas. [ignoredId] : la réservation que l'on est en train de
/// confirmer.
Map<int, Reservation> bookedTables(
  Iterable<Reservation> bookings, {
  required DateTime start,
  required DateTime end,
  int? ignoredId,
}) => {
  for (final booking in bookings)
    if (booking.id != ignoredId &&
        booking.tableId != null &&
        (booking.statut == ReservationStatus.confirmee ||
            booking.statut == ReservationStatus.honoree) &&
        booking.dateHeure.isBefore(end) &&
        booking.finPrevue.isAfter(start))
      booking.tableId!: booking,
};

/// Une nouvelle réservation saisie par le personnel (POST /reservations).
class ReservationDraft {
  const ReservationDraft({
    required this.nomClient,
    required this.telephone,
    required this.dateHeure,
    required this.nombrePersonnes,
    this.note,
    this.tableId,
  });

  final String nomClient;
  final String telephone;

  /// L'instant choisi ; envoyé à l'heure du restaurant avec son décalage.
  final DateTime dateHeure;
  final int nombrePersonnes;
  final String? note;

  /// Avec une table libre, la réservation est confirmée tout de suite.
  final int? tableId;

  Map<String, Object> toJson() => {
    'nom_client': nomClient,
    'telephone': telephone,
    'date_heure': apiDateTime(dateHeure),
    'nombre_personnes': nombrePersonnes,
    if (note case final note? when note.isNotEmpty) 'note': note,
    'restaurant_table_id': ?tableId,
  };
}

/// L'heure proposée pour une nouvelle réservation : dans une heure au moins,
/// arrondie à la demi-heure suivante (11:10 → 12:30, 11:00 → 12:00). C'est
/// une heure du restaurant ([restaurantWallTime]) : ses champs (jour,
/// heure, minutes) sont ceux des horloges du restaurant.
DateTime suggestedReservationWallTime(DateTime now) {
  final inAnHour = restaurantWallTime(now).add(const Duration(hours: 1));
  final start = DateTime.utc(
    inAnHour.year,
    inAnHour.month,
    inAnHour.day,
    inAnHour.hour,
    inAnHour.minute,
  );
  return start.add(Duration(minutes: (30 - start.minute % 30) % 30));
}

/// La table proposée pour [guests] personnes : la plus petite qui a assez
/// de places (à égalité, le plus petit numéro), parmi celles qui ne sont
/// pas dans [booked] ; `null` si aucune ne convient.
RestaurantTable? bestTableFor(
  List<RestaurantTable> tables,
  int guests, {
  Set<int> booked = const {},
}) {
  RestaurantTable? best;
  for (final table in tables) {
    if (table.capacite < guests || booked.contains(table.id)) {
      continue;
    }
    if (best == null ||
        table.capacite < best.capacite ||
        (table.capacite == best.capacite && table.numero < best.numero)) {
      best = table;
    }
  }
  return best;
}

/// « Table 4 · 6 places » ; « trop petite » quand elle n'a pas assez de
/// places pour [guests] personnes ; « réservée 19:00–21:00 » quand
/// [bookedBy] la bloque sur le créneau.
String tableChoiceLabel(
  RestaurantTable table, {
  required int guests,
  Reservation? bookedBy,
}) {
  final seats = table.capacite > 1 ? '${table.capacite} places' : '1 place';
  final detail = bookedBy != null
      ? ', réservée ${formatTime(bookedBy.dateHeure)}–'
            '${formatTime(bookedBy.finPrevue)}'
      : table.capacite < guests
      ? ', trop petite'
      : '';
  return 'Table ${table.numero} · $seats$detail';
}
