/// Lecture prudente du JSON de l'API.
///
/// Chaque lecture vérifie le type du champ. Si la réponse ne correspond pas
/// au contrat, une [FormatException] claire est levée ; les repositories la
/// transforment en message « Réponse inattendue du serveur ».
///
/// Les champs facultatifs (`optional…`) acceptent aussi une clé absente :
/// l'API n'envoie certaines clés que si la relation a été chargée.
extension JsonReader on Map<String, dynamic> {
  int requireInt(String key) {
    final value = this[key];
    if (value is int) {
      return value;
    }
    throw FormatException('Champ « $key » : nombre entier attendu.');
  }

  int? optionalInt(String key) {
    final value = this[key];
    if (value == null || value is int) {
      return value as int?;
    }
    throw FormatException('Champ « $key » : nombre entier attendu.');
  }

  String requireString(String key) {
    final value = this[key];
    if (value is String) {
      return value;
    }
    throw FormatException('Champ « $key » : texte attendu.');
  }

  String? optionalString(String key) {
    final value = this[key];
    if (value == null || value is String) {
      return value as String?;
    }
    throw FormatException('Champ « $key » : texte attendu.');
  }

  /// Un montant ou une quantité décimale (l'API envoie 12 ou 12.5).
  double requireNumber(String key) {
    final value = this[key];
    if (value is num) {
      return value.toDouble();
    }
    throw FormatException('Champ « $key » : nombre attendu.');
  }

  double? optionalNumber(String key) {
    final value = this[key];
    if (value == null) {
      return null;
    }
    if (value is num) {
      return value.toDouble();
    }
    throw FormatException('Champ « $key » : nombre attendu.');
  }

  /// Un booléen ; accepte aussi 0 et 1, au cas où.
  bool requireBool(String key) {
    final value = this[key];
    if (value is bool) {
      return value;
    }
    if (value == 0 || value == 1) {
      return value == 1;
    }
    throw FormatException('Champ « $key » : vrai ou faux attendu.');
  }

  DateTime? optionalDate(String key) {
    final value = this[key];
    if (value == null) {
      return null;
    }
    final date = value is String ? DateTime.tryParse(value) : null;
    if (date == null) {
      throw FormatException('Champ « $key » : date attendue.');
    }
    return date;
  }

  /// Une date obligatoire (« 2026-12-20T19:30:00+02:00 », « …Z ») ; le
  /// décalage est pris en compte : la date obtenue est le bon instant.
  DateTime requireDate(String key) {
    final date = optionalDate(key);
    if (date == null) {
      throw FormatException('Champ « $key » : date attendue.');
    }
    return date;
  }

  Map<String, dynamic> requireMap(String key) {
    final value = this[key];
    if (value is Map<String, dynamic>) {
      return value;
    }
    throw FormatException('Champ « $key » : objet attendu.');
  }

  Map<String, dynamic>? optionalMap(String key) {
    final value = this[key];
    if (value == null || value is Map<String, dynamic>) {
      return value as Map<String, dynamic>?;
    }
    throw FormatException('Champ « $key » : objet attendu.');
  }

  /// Une liste d'objets ; une clé absente donne une liste vide.
  List<Map<String, dynamic>> mapList(String key) {
    final value = this[key];
    if (value == null) {
      return const [];
    }
    if (value is! List) {
      throw FormatException('Champ « $key » : liste attendue.');
    }
    final result = <Map<String, dynamic>>[];
    for (final item in value) {
      if (item is! Map<String, dynamic>) {
        throw FormatException('Champ « $key » : liste d’objets attendue.');
      }
      result.add(item);
    }
    return result;
  }
}
