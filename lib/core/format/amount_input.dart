// Les montants tapés dans les champs de saisie (caisse, prix des plats).

/// Lit un montant tapé (encaissement, prix d'un plat) : « 12,50 », « 12.5 », « 1 200 ».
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
