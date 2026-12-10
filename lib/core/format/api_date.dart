// Les dates telles que l'API les attend (paramètres date, date_from,
// date_to, date_heure) : partagées par la caisse, l'administration et les
// réservations.

import 'package:furaha_restaurant/core/config/restaurant_settings.dart';

/// Une période : (date de début, date de fin), au format AAAA-MM-JJ. Un
/// « record » Dart : deux périodes identiques sont égales, ce qui en fait
/// une bonne clé pour Riverpod.
typedef DateRangeKey = (String, String);

/// Date au format de l'API : « 2026-12-03 ».
String apiDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Date et heure de l'instant [instant], à l'heure du restaurant et avec
/// son décalage : « 2026-12-20T19:30:00+02:00 ».
///
/// Le décalage rend la valeur sans ambiguïté : le serveur retrouve le même
/// instant, quel que soit son propre fuseau.
String apiDateTime(DateTime instant) {
  final zone = restaurantSettings.timeZone;
  final wall = zone.wallTime(instant);
  String two(int value) => value.toString().padLeft(2, '0');
  return '${apiDate(wall)}T${two(wall.hour)}:${two(wall.minute)}:00'
      '${zone.isoOffset}';
}
