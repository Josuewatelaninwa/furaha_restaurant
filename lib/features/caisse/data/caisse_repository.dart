import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/network/api_request.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';
import 'package:furaha_restaurant/features/caisse/domain/payment.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';

/// Les appels à l'API de la caisse : paiements, reçus, rapports.
class CaisseRepository {
  CaisseRepository(this._dio);

  final Dio _dio;

  /// POST /orders/{id}/payments. [receivedInCents] (montant reçu du client)
  /// n'est permis qu'en espèces : l'API calcule alors la monnaie (`rendu`).
  Future<OrderPayment> pay(
    int orderId, {
    required PaymentMode mode,
    required int amountInCents,
    int? receivedInCents,
  }) async {
    final json = await requestJson(
      () => _dio.post<Object?>(
        '/orders/$orderId/payments',
        data: {
          'mode': mode.apiValue,
          'montant': amountInCents / 100,
          if (mode == PaymentMode.especes && receivedInCents != null)
            'montant_recu': receivedInCents / 100,
        },
      ),
    );
    return parseApi(() => OrderPayment.fromJson(json.requireMap('data')));
  }

  /// GET /orders/{id}/receipt : le reçu PDF d'une commande payée.
  Future<Uint8List> receipt(int orderId) => requestBytes(
    () => _dio.get<List<int>>('/orders/$orderId/receipt', options: _pdf),
  );

  /// GET /reports/cash : le rapport de caisse PDF d'une période.
  Future<Uint8List> cashReport(DateRangeKey range) => requestBytes(
    () => _dio.get<List<int>>(
      '/reports/cash',
      queryParameters: {'date_from': range.$1, 'date_to': range.$2},
      options: _pdf,
    ),
  );

  /// GET /payments/summary : les encaissements d'une période.
  Future<PaymentsSummary> summary(DateRangeKey range) async {
    final json = await requestJson(
      () => _dio.get<Object?>(
        '/payments/summary',
        queryParameters: {'date_from': range.$1, 'date_to': range.$2},
      ),
    );
    return parseApi(() => PaymentsSummary.fromJson(json.requireMap('data')));
  }

  static final _pdf = Options(responseType: ResponseType.bytes);
}

/// Une période : (date de début, date de fin), au format AAAA-MM-JJ. Un
/// « record » Dart : deux périodes identiques sont égales, ce qui en fait
/// une bonne clé pour Riverpod.
typedef DateRangeKey = (String, String);

/// Date au format de l'API : « 2026-12-03 ».
String apiDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

final caisseRepositoryProvider = Provider<CaisseRepository>(
  (ref) => CaisseRepository(ref.watch(dioProvider)),
);

/// Le reçu PDF d'une commande.
final receiptProvider = FutureProvider.autoDispose.family<Uint8List, int>(
  (ref, orderId) => ref.watch(caisseRepositoryProvider).receipt(orderId),
);

/// Le rapport de caisse PDF d'une période.
final cashReportProvider = FutureProvider.autoDispose
    .family<Uint8List, DateRangeKey>(
      (ref, range) => ref.watch(caisseRepositoryProvider).cashReport(range),
    );

/// Le résumé des encaissements d'une période.
final paymentsSummaryProvider = FutureProvider.autoDispose
    .family<PaymentsSummary, DateRangeKey>(
      (ref, range) => ref.watch(caisseRepositoryProvider).summary(range),
    );
