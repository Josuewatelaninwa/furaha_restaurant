import 'package:furaha_restaurant/core/config/restaurant_settings.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';

export 'package:furaha_restaurant/core/format/amount_input.dart';

/// Les moyens de paiement acceptés par l'API.
enum PaymentMode {
  especes('especes', 'Espèces'),
  carte('carte', 'Carte'),
  mobileMoney('mobile_money', 'Mobile money');

  const PaymentMode(this.apiValue, this.defaultLabel);

  final String apiValue;

  /// Le libellé de l'app, quand le restaurant n'en donne pas.
  final String defaultLabel;

  /// Le libellé affiché : celui du restaurant (GET /restaurant), sinon
  /// celui de l'app.
  String get label =>
      restaurantSettings.paymentModeLabel(apiValue) ?? defaultLabel;

  /// Le mode de code [apiValue], ou `null` s'il est inconnu de l'app.
  static PaymentMode? fromApi(String apiValue) {
    for (final mode in values) {
      if (mode.apiValue == apiValue) {
        return mode;
      }
    }
    return null;
  }

  /// Libellé d'un mode reçu de l'API (le texte brut s'il est inconnu).
  static String labelOf(String apiValue) =>
      fromApi(apiValue)?.label ??
      restaurantSettings.paymentModeLabel(apiValue) ??
      apiValue;

  /// Les modes proposés à la caisse : ceux que le restaurant accepte (GET
  /// /restaurant), dans son ordre, et que l'app sait encaisser. Si la
  /// liste du restaurant n'en contient aucun, tous ceux de l'app.
  static List<PaymentMode> get offered {
    final modes = [
      for (final option in restaurantSettings.paymentModes)
        ?fromApi(option.code),
    ];
    return modes.isEmpty ? values : modes;
  }
}

/// Les encaissements d'une période, par mode de paiement.
class PaymentsSummary {
  const PaymentsSummary({
    required this.dateFrom,
    required this.dateTo,
    required this.total,
    required this.count,
    required this.byMode,
  });

  /// Lit `{date_from, date_to, total_encaisse, nombre_paiements, par_mode}`.
  factory PaymentsSummary.fromJson(Map<String, dynamic> json) {
    final byMode = json.requireMap('par_mode');
    return PaymentsSummary(
      dateFrom: json.requireString('date_from'),
      dateTo: json.requireString('date_to'),
      total: json.requireNumber('total_encaisse'),
      count: json.requireInt('nombre_paiements'),
      byMode: {
        for (final mode in PaymentMode.values)
          if (byMode.optionalMap(mode.apiValue) case final entry?)
            mode: (
              entry.requireNumber('montant'),
              entry.requireInt('nombre_paiements'),
            ),
      },
    );
  }

  final String dateFrom;
  final String dateTo;
  final double total;
  final int count;

  /// Pour chaque mode : (montant, nombre de paiements).
  final Map<PaymentMode, (double, int)> byMode;
}
