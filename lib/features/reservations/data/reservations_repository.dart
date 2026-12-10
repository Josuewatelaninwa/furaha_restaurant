import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/network/api_request.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';
import 'package:furaha_restaurant/features/reservations/domain/reservation.dart';

/// Les appels à l'API pour les réservations (serveur et administration ;
/// la cuisine et la caisse reçoivent un 403).
class ReservationsRepository {
  ReservationsRepository(this._dio);

  final Dio _dio;

  /// GET /reservations : triées de la plus proche à la plus lointaine.
  Future<Paginated<Reservation>> list(
    Map<String, Object> filters, {
    int perPage = 100,
  }) async {
    final json = await requestJson(
      () => _dio.get<Object?>(
        '/reservations',
        queryParameters: {...filters, 'per_page': perPage},
      ),
    );
    return parseApi(() => Paginated.fromJson(json, Reservation.fromJson));
  }

  /// POST /reservations : « demandée » sans table, « confirmée » avec une
  /// table libre. Erreur 409 si la table est déjà réservée sur le créneau.
  Future<Reservation> create(ReservationDraft draft) =>
      _send(() => _dio.post<Object?>('/reservations', data: draft.toJson()));

  /// PATCH /reservations/{id}/confirm : attribue la table [tableId].
  Future<Reservation> confirm(int id, {required int tableId}) => _send(
    () => _dio.patch<Object?>(
      '/reservations/$id/confirm',
      data: {'restaurant_table_id': tableId},
    ),
  );

  /// PATCH /reservations/{id}/cancel : la table redevient libre sur le
  /// créneau.
  Future<Reservation> cancel(int id) =>
      _send(() => _dio.patch<Object?>('/reservations/$id/cancel'));

  /// PATCH /reservations/{id}/honor : le client est venu.
  Future<Reservation> honor(int id) =>
      _send(() => _dio.patch<Object?>('/reservations/$id/honor'));

  Future<Reservation> _send(
    Future<Response<Object?>> Function() request,
  ) async {
    final json = await requestJson(request);
    return parseApi(() => Reservation.fromJson(json.requireMap('data')));
  }
}

final reservationsRepositoryProvider = Provider<ReservationsRepository>(
  (ref) => ReservationsRepository(ref.watch(dioProvider)),
);

/// Les réservations qui correspondent à un filtre (jour, statuts).
final reservationsProvider = FutureProvider.autoDispose
    .family<List<Reservation>, ReservationsFilter>(
      (ref, filter) async =>
          (await ref
                  .watch(reservationsRepositoryProvider)
                  .list(reservationsQuery(filter)))
              .items,
    );

/// Les réservations qui bloquent une table un jour donné (AAAA-MM-JJ) :
/// confirmées ou honorées. Sert à ne proposer que les tables libres sur un
/// créneau ; le backend vérifie de toute façon (erreur 409).
final dayBookingsProvider = FutureProvider.autoDispose
    .family<List<Reservation>, String>(
      (ref, date) async =>
          (await ref.watch(reservationsRepositoryProvider).list({
            'date': date,
            'statut':
                '${ReservationStatus.confirmee.apiValue},'
                '${ReservationStatus.honoree.apiValue}',
          })).items,
    );

/// Nombre de demandes à confirmer (statut « demandée », toutes dates) :
/// pastille de l'onglet « Réservations ».
final pendingReservationsCountProvider = FutureProvider.autoDispose<int>(
  (ref) async =>
      (await ref
              .watch(reservationsRepositoryProvider)
              .list(
                reservationsQuery(
                  reservationsFilter(
                    statuses: const {ReservationStatus.demandee},
                  ),
                ),
                perPage: 1,
              ))
          .total,
);
