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
}

final tablesRepositoryProvider = Provider<TablesRepository>(
  (ref) => TablesRepository(ref.watch(dioProvider)),
);

/// Les tables, rechargées à chaque ouverture de l'écran.
final tablesProvider = FutureProvider.autoDispose<List<RestaurantTable>>(
  (ref) => ref.watch(tablesRepositoryProvider).list(),
);
