import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/format/api_date.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/network/api_request.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';
import 'package:furaha_restaurant/features/admin/domain/stats.dart';

/// Les statistiques et le rapport journalier (réservés à l'administration).
class StatsRepository {
  StatsRepository(this._dio);

  final Dio _dio;

  /// Les paramètres de période communs à toutes les statistiques.
  static Map<String, Object> _period(DateRangeKey range) => {
    'date_from': range.$1,
    'date_to': range.$2,
  };

  /// GET /stats/summary → `{data: {...}}`.
  Future<StatsSummary> summary(DateRangeKey range) async {
    final json = await requestJson(
      () =>
          _dio.get<Object?>('/stats/summary', queryParameters: _period(range)),
    );
    return parseApi(() => StatsSummary.fromJson(json.requireMap('data')));
  }

  /// GET /stats/sales-by-day → `{data: {ventes: [...]}}`, un élément par
  /// jour de la période (y compris les jours sans vente).
  Future<List<DailySales>> salesByDay(DateRangeKey range) async {
    final json = await requestJson(
      () => _dio.get<Object?>(
        '/stats/sales-by-day',
        queryParameters: _period(range),
      ),
    );
    return parseApi(
      () => [
        for (final day in json.requireMap('data').mapList('ventes'))
          DailySales.fromJson(day),
      ],
    );
  }

  /// GET /stats/top-items → `{data: {plats: [...]}}`, du plus vendu au
  /// moins vendu.
  Future<List<TopItem>> topItems(DateRangeKey range, {int limit = 5}) async {
    final json = await requestJson(
      () => _dio.get<Object?>(
        '/stats/top-items',
        queryParameters: {..._period(range), 'limit': limit},
      ),
    );
    return parseApi(
      () => [
        for (final item in json.requireMap('data').mapList('plats'))
          TopItem.fromJson(item),
      ],
    );
  }

  /// Les trois appels du tableau de bord, lancés en même temps.
  /// `Future.wait` attend les trois ; si l'un échoue, son erreur remonte.
  Future<Dashboard> dashboard(DateRangeKey range) async {
    final results = await Future.wait<Object>([
      summary(range),
      salesByDay(range),
      topItems(range),
    ]);
    return Dashboard(
      summary: results[0] as StatsSummary,
      days: results[1] as List<DailySales>,
      topItems: results[2] as List<TopItem>,
    );
  }

  /// GET /reports/daily?date=AAAA-MM-JJ → le rapport du jour en PDF.
  Future<Uint8List> dailyReport(String date) => requestBytes(
    () => _dio.get<List<int>>(
      '/reports/daily',
      queryParameters: {'date': date},
      options: Options(responseType: ResponseType.bytes),
    ),
  );
}

final statsRepositoryProvider = Provider<StatsRepository>(
  (ref) => StatsRepository(ref.watch(dioProvider)),
);

/// Le tableau de bord d'une période.
final dashboardProvider = FutureProvider.autoDispose
    .family<Dashboard, DateRangeKey>(
      (ref, range) => ref.watch(statsRepositoryProvider).dashboard(range),
    );

/// Le rapport journalier PDF d'une date (AAAA-MM-JJ).
final dailyReportProvider = FutureProvider.autoDispose
    .family<Uint8List, String>(
      (ref, date) => ref.watch(statsRepositoryProvider).dailyReport(date),
    );
