import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/network/api_request.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';

/// Les informations générales du restaurant : GET /restaurant, ouvert à
/// tous les rôles connectés.
class RestaurantRepository {
  RestaurantRepository(this._dio);

  final Dio _dio;

  /// L'objet `data` de la réponse, tel quel :
  /// `{nom, adresse, telephone, devise, fuseau_horaire, modes_paiement}`.
  ///
  /// Il est lu par `RestaurantSettings.fromApi`, et gardé en cache sous
  /// cette forme : une valeur que l'app ne sait pas encore lire aujourd'hui
  /// pourra l'être par une version suivante.
  Future<Map<String, dynamic>> fetch() async {
    final json = await requestJson(() => _dio.get<Object?>('/restaurant'));
    return parseApi(() => json.requireMap('data'));
  }
}

final restaurantRepositoryProvider = Provider<RestaurantRepository>(
  (ref) => RestaurantRepository(ref.watch(dioProvider)),
);
