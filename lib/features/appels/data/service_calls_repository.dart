import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/network/api_request.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';
import 'package:furaha_restaurant/features/appels/domain/service_call.dart';

/// Les appels à l'API pour les appels des tables.
class ServiceCallsRepository {
  ServiceCallsRepository(this._dio);

  final Dio _dio;

  /// GET /service-calls : les plus anciens d'abord pour ceux en attente,
  /// les plus récents d'abord pour ceux déjà traités.
  Future<Paginated<ServiceCall>> list(
    ServiceCallStatus status, {
    int perPage = 100,
  }) async {
    final json = await requestJson(
      () => _dio.get<Object?>(
        '/service-calls',
        queryParameters: {'statut': status.apiValue, 'per_page': perPage},
      ),
    );
    return parseApi(() => Paginated.fromJson(json, ServiceCall.fromJson));
  }

  /// PATCH /service-calls/{id}/handle : « je m'en occupe ». Erreur 409 si
  /// quelqu'un l'a déjà pris en charge.
  Future<ServiceCall> handle(int id) async {
    final json = await requestJson(
      () => _dio.patch<Object?>('/service-calls/$id/handle'),
    );
    return parseApi(() => ServiceCall.fromJson(json.requireMap('data')));
  }
}

final serviceCallsRepositoryProvider = Provider<ServiceCallsRepository>(
  (ref) => ServiceCallsRepository(ref.watch(dioProvider)),
);

/// Les appels d'un statut (en attente ou traités).
final serviceCallsProvider = FutureProvider.autoDispose
    .family<List<ServiceCall>, ServiceCallStatus>(
      (ref, status) async =>
          (await ref.watch(serviceCallsRepositoryProvider).list(status)).items,
    );

/// Nombre d'appels en attente, pour la pastille de l'onglet « Appels ».
final pendingCallsCountProvider = FutureProvider.autoDispose<int>(
  (ref) async =>
      (await ref
              .watch(serviceCallsRepositoryProvider)
              .list(ServiceCallStatus.enAttente, perPage: 1))
          .total,
);
