import 'package:furaha_restaurant/core/network/json_reader.dart';

/// Les moyens de paiement acceptés par l'API.
enum PaymentMode {
  especes('especes', 'Espèces'),
  carte('carte', 'Carte'),
  mobileMoney('mobile_money', 'Mobile money');

  const PaymentMode(this.apiValue, this.label);

  final String apiValue;
  final String label;

  /// Libellé d'un mode reçu de l'API (le texte brut s'il est inconnu).
  static String labelOf(String apiValue) {
    for (final mode in values) {
      if (mode.apiValue == apiValue) {
        return mode.label;
      }
    }
    return apiValue;
  }
}

/// Lit un montant tapé par le caissier : « 12,50 », « 12.5 », « 1 200 ».
/// Renvoie le montant en centimes, ou `null` s'il est illisible (ou s'il a
/// plus de deux décimales). Compter en centimes évite les erreurs
/// d'arrondi des nombres à virgule.
int? parseAmountInCents(String text) {
  final cleaned = text
      .replaceAll(' ', '')
      .replaceAll(String.fromCharCode(0x00A0), '')
      .replaceAll(String.fromCharCode(0x202F), '')
      .replaceAll(',', '.');
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(cleaned)) {
    return null;
  }
  final parts = cleaned.split('.');
  final units = int.parse(parts[0]);
  final decimals = parts.length == 2 ? parts[1].padRight(2, '0') : '00';
  return units * 100 + int.parse(decimals);
}

/// Montant pour un champ de saisie : « 12,50 » (sans séparateur de milliers).
String amountForInput(double amount) {
  final cents = (amount * 100).round();
  return '${cents ~/ 100},${(cents % 100).toString().padLeft(2, '0')}';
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
