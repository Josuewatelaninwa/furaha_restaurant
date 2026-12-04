import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';

/// Erreur levée quand la réponse ne correspond pas au contrat de l'API.
const unexpectedResponse = ApiException(
  kind: ApiErrorKind.unexpected,
  message: ApiException.unexpectedResponseMessage,
);

/// Envoie une requête et renvoie son corps JSON (un objet).
///
/// Toute erreur devient une [ApiException] au message lisible : les écrans
/// n'ont jamais à connaître dio.
Future<Map<String, dynamic>> requestJson(
  Future<Response<Object?>> Function() request,
) async {
  try {
    final response = await request();
    final data = response.data;
    if (data is Map<String, dynamic>) {
      return data;
    }
    throw unexpectedResponse;
  } on DioException catch (error) {
    throw ApiException.fromDio(error);
  }
}

/// Envoie une requête dont le corps de réponse ne sert pas.
Future<void> requestVoid(Future<Response<Object?>> Function() request) async {
  try {
    await request();
  } on DioException catch (error) {
    throw ApiException.fromDio(error);
  }
}

/// Télécharge un fichier (un PDF par exemple) et renvoie ses octets.
///
/// En cas d'erreur, le serveur répond en JSON (`{message}`), mais dio l'a
/// reçu en octets : on le relit en JSON pour garder le message de l'API.
Future<Uint8List> requestBytes(
  Future<Response<List<int>>> Function() request,
) async {
  try {
    final response = await request();
    final data = response.data;
    if (data == null || data.isEmpty) {
      throw unexpectedResponse;
    }
    return Uint8List.fromList(data);
  } on DioException catch (error) {
    throw ApiException.fromDio(_withJsonBody(error));
  }
}

DioException _withJsonBody(DioException error) {
  final response = error.response;
  final data = response?.data;
  if (response == null || data is! List<int>) {
    return error;
  }
  try {
    return error.copyWith(
      response: Response<Object?>(
        requestOptions: response.requestOptions,
        statusCode: response.statusCode,
        headers: response.headers,
        data: jsonDecode(utf8.decode(data)),
      ),
    );
  } on FormatException {
    return error;
  }
}

/// Convertit le JSON en objets Dart. Un JSON qui ne respecte pas le contrat
/// devient une [ApiException] (« Réponse inattendue du serveur »).
T parseApi<T>(T Function() parse) {
  try {
    return parse();
  } on FormatException {
    throw unexpectedResponse;
  }
}

/// Une page de résultats, au format des listes paginées de Laravel :
/// `{data: [...], meta: {current_page, last_page, total}}`.
class Paginated<T> {
  const Paginated({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  /// Lit une page ; sans `meta`, la liste est considérée comme complète.
  factory Paginated.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic> json) parseItem,
  ) {
    final items = [for (final item in json.mapList('data')) parseItem(item)];
    final meta = json.optionalMap('meta');
    if (meta == null) {
      return Paginated(
        items: items,
        currentPage: 1,
        lastPage: 1,
        total: items.length,
      );
    }
    return Paginated(
      items: items,
      currentPage: meta.requireInt('current_page'),
      lastPage: meta.requireInt('last_page'),
      total: meta.requireInt('total'),
    );
  }

  final List<T> items;
  final int currentPage;
  final int lastPage;
  final int total;

  /// Vrai s'il reste des pages à charger.
  bool get hasMore => currentPage < lastPage;
}
