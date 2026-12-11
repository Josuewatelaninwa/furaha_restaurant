import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/realtime/realtime_client.dart';
import 'package:furaha_restaurant/features/reservations/data/reservations_repository.dart';
import 'package:furaha_restaurant/features/reservations/domain/reservation.dart';

/// Les deux messages temps réel du canal des réservations (backend :
/// app/Events/ReservationCreated.php et ReservationStatusChanged.php). Les
/// deux portent la réservation complète, au même format que l'API :
/// `{reservation}`, plus `ancien_statut` pour un changement de statut.
const reservationCreatedEvent = 'reservation.creee';
const reservationStatusChangedEvent = 'reservation.statut-modifie';

/// La réservation portée par un message temps réel, ou `null` si le
/// message ne concerne pas les réservations ou est illisible.
Reservation? reservationFromEvent(RealtimeEvent event) {
  if (event.name != reservationCreatedEvent &&
      event.name != reservationStatusChangedEvent) {
    return null;
  }
  final json = event.data['reservation'];
  if (json is! Map<String, dynamic>) {
    return null;
  }
  try {
    return Reservation.fromJson(json);
  } on FormatException {
    return null;
  }
}

/// Les réservations qui correspondent à un filtre (jour, statuts).
///
/// Chargées une fois par l'API, puis tenues à jour sur place, sans
/// nouvelle requête :
/// - par les messages temps réel (réservation créée, statut changé par un
///   collègue ou par le client) ;
/// - par [apply], après une action faite sur ce téléphone.
///
/// Une même réservation reçue deux fois (la réponse de l'API, puis le
/// message temps réel de la même action) n'apparaît qu'une fois : voir
/// [mergeReservation].
class ReservationsListController extends AsyncNotifier<List<Reservation>> {
  ReservationsListController(this.filter);

  final ReservationsFilter filter;

  @override
  Future<List<Reservation>> build() async {
    // Les messages reçus pendant le premier chargement sont gardés, puis
    // appliqués à la réponse : elle a pu partir avant le changement.
    final early = <Reservation>[];
    var loaded = false;
    ref.listen(realtimeEventsProvider, (_, next) {
      final event = next.value;
      final reservation = event == null ? null : reservationFromEvent(event);
      if (reservation == null) {
        return;
      }
      if (loaded) {
        apply(reservation);
      } else {
        early.add(reservation);
      }
    });
    final page = await ref
        .watch(reservationsRepositoryProvider)
        .list(reservationsQuery(filter));
    loaded = true;
    return early.fold<List<Reservation>>(
      page.items,
      (list, reservation) => mergeReservation(list, reservation, filter),
    );
  }

  /// Ajoute, remplace ou retire [reservation] selon le filtre. Sans effet
  /// tant que la liste n'est pas chargée.
  void apply(Reservation reservation) {
    final current = state.value;
    if (current == null) {
      return;
    }
    state = AsyncData(mergeReservation(current, reservation, filter));
  }
}

final reservationsProvider = AsyncNotifierProvider.autoDispose
    .family<ReservationsListController, List<Reservation>, ReservationsFilter>(
      ReservationsListController.new,
    );
