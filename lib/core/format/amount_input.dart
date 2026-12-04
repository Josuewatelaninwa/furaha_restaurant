// Les montants tapés dans les champs de saisie (caisse, prix des plats).

import 'package:furaha_restaurant/core/config/restaurant_settings.dart';

/// Lit un montant tapé (encaissement, prix d'un plat) : « 12,50 », « 12.5 », « 1 200 ».
/// Renvoie le montant en centimes, ou `null` s'il est illisible (ou s'il a
/// plus de décimales que la devise n'en compte : deux pour le dollar,
/// aucune pour le franc congolais). Compter en centimes évite les erreurs
/// d'arrondi des nombres à virgule.
int? parseAmountInCents(String text, {Currency? currency}) {
  final cleaned = text
      .replaceAll(' ', '')
      .replaceAll(String.fromCharCode(0x00A0), '')
      .replaceAll(String.fromCharCode(0x202F), '')
      .replaceAll(',', '.');
  final maxDecimals = (currency ?? restaurantSettings.currency).decimals;
  final pattern = maxDecimals == 0
      ? RegExp(r'^\d+$')
      : RegExp(
          r'^\d+(\.\d{1,'
          '$maxDecimals'
          r'})?$',
        );
  if (!pattern.hasMatch(cleaned)) {
    return null;
  }
  final parts = cleaned.split('.');
  final units = int.parse(parts[0]);
  final decimals = parts.length == 2 ? parts[1].padRight(2, '0') : '00';
  return units * 100 + int.parse(decimals);
}

/// Un exemple de montant à taper, pour les aides et les erreurs :
/// « 12,50 » en dollars, « 35000 » en francs congolais.
String amountExample({Currency? currency}) =>
    (currency ?? restaurantSettings.currency).decimals == 0 ? '35000' : '12,50';

/// Montant pour un champ de saisie, sans séparateur de milliers : « 12,50 »
/// en dollars, « 35000 » en francs congolais (sans centimes).
String amountForInput(double amount, {Currency? currency}) {
  if ((currency ?? restaurantSettings.currency).decimals == 0) {
    return '${amount.round()}';
  }
  final cents = (amount * 100).round();
  return '${cents ~/ 100},${(cents % 100).toString().padLeft(2, '0')}';
}
