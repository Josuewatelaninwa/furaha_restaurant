// Les dates telles que l'API les attend (paramètres date, date_from,
// date_to) : partagées par la caisse et l'administration.

/// Une période : (date de début, date de fin), au format AAAA-MM-JJ. Un
/// « record » Dart : deux périodes identiques sont égales, ce qui en fait
/// une bonne clé pour Riverpod.
typedef DateRangeKey = (String, String);

/// Date au format de l'API : « 2026-12-03 ».
String apiDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
