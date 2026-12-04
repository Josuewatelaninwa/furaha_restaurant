/// Mise en forme des montants, heures et durées, à la française.
///
/// Écrites à la main (quelques lignes) plutôt qu'avec le paquet intl : pas
/// de dépendance en plus, et un comportement identique dans les tests.
library;

/// Espace insécable (U+00A0) : sépare les milliers et colle la devise au
/// montant, sans retour à la ligne entre les deux.
final nbsp = String.fromCharCode(0x00A0);

/// Montant au format français : « 1 234,50 », suivi de la devise si elle
/// est connue (« 1 234,50 USD »).
///
/// L'API ne fournit pas encore la devise (DEMANDE AU BACKEND n° 2) : en
/// attendant, les montants s'affichent sans devise.
String formatMoney(num amount, {String? currency}) {
  final cents = (amount * 100).round();
  final digits = (cents.abs() ~/ 100).toString();
  final decimals = (cents.abs() % 100).toString().padLeft(2, '0');
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      grouped.write(nbsp);
    }
    grouped.write(digits[i]);
  }
  final text = '${cents < 0 ? '-' : ''}$grouped,$decimals';
  if (currency == null || currency.isEmpty) {
    return text;
  }
  return '$text$nbsp$currency';
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');

/// Heure locale du téléphone : « 14:05 ».
String formatTime(DateTime date) {
  final local = date.toLocal();
  return '${_twoDigits(local.hour)}:${_twoDigits(local.minute)}';
}

/// Jour et heure : « aujourd’hui 14:05 », « hier 09:30 » ou « 03/12 14:05 ».
String formatDateTime(DateTime date, {required DateTime now}) {
  final local = date.toLocal();
  final localNow = now.toLocal();
  final today = DateTime(localNow.year, localNow.month, localNow.day);
  final day = DateTime(local.year, local.month, local.day);
  final time = formatTime(local);
  final difference = today.difference(day).inDays;
  if (difference == 0) {
    return 'aujourd’hui $time';
  }
  if (difference == 1) {
    return 'hier $time';
  }
  return '${_twoDigits(local.day)}/${_twoDigits(local.month)} $time';
}

/// Temps écoulé depuis [since] : « à l’instant », « 5 min », « 1 h 05 ».
String formatElapsed(DateTime since, {required DateTime now}) {
  final minutes = now.difference(since).inMinutes;
  if (minutes < 1) {
    return 'à l’instant';
  }
  if (minutes < 60) {
    return '$minutes min';
  }
  return '${minutes ~/ 60} h ${_twoDigits(minutes % 60)}';
}

/// Attente depuis [since] : « à l’instant », « depuis 5 min ».
String formatSince(DateTime since, {required DateTime now}) {
  final elapsed = formatElapsed(since, now: now);
  return now.difference(since).inMinutes < 1 ? elapsed : 'depuis $elapsed';
}
