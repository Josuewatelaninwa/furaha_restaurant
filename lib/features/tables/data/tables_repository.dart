import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/network/api_request.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';
import 'package:furaha_restaurant/features/tables/domain/restaurant_table.dart';

/// Les appels à l'API pour les tables.
class TablesRepository {
  TablesRepository(this._dio);

  final Dio _dio;

  /// GET /tables → `{data: [...]}`, triées par numéro.
  Future<List<RestaurantTable>> list() async {
    final json = await requestJson(() => _dio.get<Object?>('/tables'));
    return parseApi(
      () => [
        for (final item in json.mapList('data')) RestaurantTable.fromJson(item),
      ],
    );
  }

  /// POST /tables (sans [id]) ou PATCH /tables/{id} (admin).
  Future<RestaurantTable> save({
    int? id,
    required int numero,
    required int capacite,
    TableStatus? statut,
  }) async {
    final data = {
      'numero': numero,
      'capacite': capacite,
      'statut': ?statut?.apiValue,
    };
    final json = await requestJson(
      () => id == null
          ? _dio.post<Object?>('/tables', data: data)
          : _dio.patch<Object?>('/tables/$id', data: data),
    );
    return parseApi(() => RestaurantTable.fromJson(json.requireMap('data')));
  }

  /// DELETE /tables/{id} : refusé (409) si la table a des commandes.
  Future<void> delete(int id) =>
      requestVoid(() => _dio.delete<Object?>('/tables/$id'));

  /// POST /tables/{id}/qr-code/regenerate : nouveau QR code ; l'ancien ne
  /// fonctionne plus.
  Future<RestaurantTable> regenerateQrCode(int id) async {
    final json = await requestJson(
      () => _dio.post<Object?>('/tables/$id/qr-code/regenerate'),
    );
    return parseApi(() => RestaurantTable.fromJson(json.requireMap('data')));
  }

  /// GET /tables/qr-codes → la planche PDF des QR codes, à imprimer.
  Future<Uint8List> qrCodesSheet() => requestBytes(
    () => _dio.get<List<int>>(
      '/tables/qr-codes',
      options: Options(responseType: ResponseType.bytes),
    ),
  );
}

final tablesRepositoryProvider = Provider<TablesRepository>(
  (ref) => TablesRepository(ref.watch(dioProvider)),
);

/// Les tables, rechargées à chaque ouverture de l'écran.
final tablesProvider = FutureProvider.autoDispose<List<RestaurantTable>>(
  (ref) => ref.watch(tablesRepositoryProvider).list(),
);

/// La planche PDF des QR codes de toutes les tables (admin).
final qrCodesSheetProvider = FutureProvider.autoDispose<Uint8List>(
  (ref) => ref.watch(tablesRepositoryProvider).qrCodesSheet(),
);
