/// Mise en forme des montants, heures et durées, à la française.
///
/// Écrites à la main (quelques lignes) plutôt qu'avec le paquet intl : pas
/// de dépendance en plus, et un comportement identique dans les tests.
///
/// Les heures sont celles du restaurant (son fuseau horaire, donné par
/// l'API, sinon par le cache ou la configuration), et non celles du réglage
/// de chaque téléphone : tout le personnel voit les mêmes heures.
library;

import 'package:furaha_restaurant/core/config/restaurant_settings.dart';

export 'package:furaha_restaurant/core/config/restaurant_settings.dart'
    show Currency, restaurantSettings;

/// Espace insécable (U+00A0) : sépare les milliers et colle la devise au
/// montant, sans retour à la ligne entre les deux.
final nbsp = String.fromCharCode(0x00A0);

/// Montant au format français, suivi du symbole de la devise :
/// « 1 234,50 $ », « 35 000 FC ».
///
/// La devise est celle des prix du restaurant ([RestaurantSettings], réglée
/// dans la configuration), sauf si [currency] en indique une autre. Le
/// franc congolais s'affiche sans centimes.
String formatMoney(num amount, {Currency? currency}) {
  final shown = currency ?? restaurantSettings.currency;
  return '${formatAmount(amount, currency: shown)}$nbsp${shown.symbol}';
}

/// Le montant seul, sans symbole : « 1 234,50 » (dollar), « 35 000 »
/// (franc congolais).
String formatAmount(num amount, {Currency? currency}) {
  final decimals = (currency ?? restaurantSettings.currency).decimals;
  var factor = 1;
  for (var i = 0; i < decimals; i++) {
    factor *= 10;
  }
  final units = (amount * factor).round();
  final whole = _groupThousands(units.abs() ~/ factor);
  final sign = units < 0 ? '-' : '';
  if (decimals == 0) {
    return '$sign$whole';
  }
  final fraction = (units.abs() % factor).toString().padLeft(decimals, '0');
  return '$sign$whole,$fraction';
}

/// « 1234567 » → « 1 234 567 » (espaces insécables entre les milliers).
String _groupThousands(int value) {
  final digits = value.toString();
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      grouped.write(nbsp);
    }
    grouped.write(digits[i]);
  }
  return grouped.toString();
}

/// Nombre entier arrondi, milliers séparés : « 25 000 ».
String formatInteger(num value) {
  final rounded = value.round();
  return '${rounded < 0 ? '-' : ''}${_groupThousands(rounded.abs())}';
}

/// Pourcentage à une décimale au plus : « 12,5 % », « 3 % » ; avec
/// [signed], le signe + des hausses : « +12,5 % ».
String formatPercent(num value, {bool signed = false}) {
  final tenths = (value * 10).round();
  final whole = tenths.abs() ~/ 10;
  final decimal = tenths.abs() % 10;
  final number = decimal == 0 ? '$whole' : '$whole,$decimal';
  final sign = tenths < 0 ? '-' : (signed && tenths > 0 ? '+' : '');
  return '$sign$number$nbsp%';
}

const _weekdays = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];
const _months = [
  'janv.',
  'févr.',
  'mars',
  'avr.',
  'mai',
  'juin',
  'juil.',
  'août',
  'sept.',
  'oct.',
  'nov.',
  'déc.',
];

/// Un jour, en court : « jeu. 3 déc. ».
String formatDay(DateTime date) =>
    '${_weekdays[date.weekday - 1]} ${date.day}$nbsp${_months[date.month - 1]}';

/// Taille d'un fichier, arrondie au-dessus : « 850 Ko », « 2,4 Mo ».
String formatFileSize(int bytes) {
  const kilo = 1024;
  if (bytes < kilo * kilo) {
    return '${(bytes / kilo).ceil()}${nbsp}Ko';
  }
  // En dixièmes de Mo, arrondis au-dessus : 2,01 Mo s'écrit « 2,1 Mo »
  // (et non « 2,0 Mo », qui laisserait croire que la limite est respectée).
  final tenths = (bytes * 10 / (kilo * kilo)).ceil();
  return '${tenths ~/ 10},${tenths % 10}${nbsp}Mo';
}

/// Un nom entre guillemets français, avec les espaces insécables :
/// « Boissons ».
String quoted(String text) => '«$nbsp$text$nbsp»';

String _twoDigits(int value) => value.toString().padLeft(2, '0');

/// L'heure qu'il est au restaurant à l'instant [instant] (son fuseau
/// horaire, pas celui du téléphone). Sert à savoir quel jour on est
/// (« aujourd'hui », les 7 derniers jours…).
DateTime restaurantWallTime(DateTime instant) =>
    restaurantSettings.timeZone.wallTime(instant);

/// Heure du restaurant : « 14:05 ».
String formatTime(DateTime date) {
  final wall = restaurantWallTime(date);
  return '${_twoDigits(wall.hour)}:${_twoDigits(wall.minute)}';
}

/// Jour et heure : « aujourd’hui 14:05 », « hier 09:30 » ou « 03/12 14:05 ».
String formatDateTime(DateTime date, {required DateTime now}) {
  final wall = restaurantWallTime(date);
  final wallNow = restaurantWallTime(now);
  final today = DateTime.utc(wallNow.year, wallNow.month, wallNow.day);
  final day = DateTime.utc(wall.year, wall.month, wall.day);
  final time = formatTime(date);
  final difference = today.difference(day).inDays;
  if (difference == 0) {
    return 'aujourd’hui $time';
  }
  if (difference == 1) {
    return 'hier $time';
  }
  return '${_twoDigits(wall.day)}/${_twoDigits(wall.month)} $time';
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
