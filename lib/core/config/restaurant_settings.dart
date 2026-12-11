/// Les réglages du restaurant qui changent l'affichage : son nom, ses
/// coordonnées, la devise des prix, l'autre devise acceptée, le fuseau
/// horaire et les modes de paiement.
///
/// D'où ils viennent, du plus fiable au moins fiable :
/// 1. l'API (GET /restaurant), lue après chaque connexion ;
/// 2. la dernière réponse de l'API, gardée sur le téléphone (cache) ;
/// 3. la configuration de l'app (`--dart-define`, fichier `config/*.json`),
///    en dernier recours (premier lancement sans réseau).
///
/// Le chargement et le cache sont dans lib/features/restaurant ; ce fichier
/// ne contient que les valeurs et leur lecture.
library;

/// Les devises que l'app sait afficher.
enum Currency {
  /// Le dollar américain : « 12,50 $ ».
  usd('USD', r'$', 'dollar américain', decimals: 2),

  /// Le franc congolais : « 35 000 FC » (on ne compte pas les centimes).
  cdf('CDF', 'FC', 'franc congolais', decimals: 0);

  const Currency(this.code, this.symbol, this.name, {required this.decimals});

  /// Le code international (ISO 4217), comme dans le `.env` du backend.
  final String code;

  /// Le symbole écrit après le montant.
  final String symbol;

  /// Le nom en toutes lettres.
  final String name;

  /// Le nombre de chiffres après la virgule.
  final int decimals;

  /// La devise de code [code] (« USD », « cdf »…), ou `null`.
  static Currency? fromCode(String code) {
    final wanted = code.trim().toUpperCase();
    for (final currency in values) {
      if (currency.code == wanted) {
        return currency;
      }
    }
    return null;
  }
}

/// Le fuseau horaire du restaurant : son nom et son décalage par rapport à
/// l'heure universelle (UTC).
///
/// La RD Congo et ses voisins ne changent pas d'heure en été : un
/// décalage fixe suffit, sans base de données des fuseaux.
class RestaurantTimeZone {
  const RestaurantTimeZone(this.name, this.offset);

  /// Lubumbashi, l'est de la RD Congo : UTC+2. C'est le fuseau du PC de
  /// développement (« (UTC+02:00) Harare, Pretoria » dans Windows).
  static const lubumbashi = RestaurantTimeZone(
    'Africa/Lubumbashi',
    Duration(hours: 2),
  );

  /// Kinshasa, l'ouest de la RD Congo : UTC+1.
  static const kinshasa = RestaurantTimeZone(
    'Africa/Kinshasa',
    Duration(hours: 1),
  );

  /// Les fuseaux reconnus par leur nom.
  static const known = [
    lubumbashi,
    kinshasa,
    RestaurantTimeZone('Africa/Goma', Duration(hours: 2)),
    RestaurantTimeZone('Africa/Kigali', Duration(hours: 2)),
    RestaurantTimeZone('Africa/Bujumbura', Duration(hours: 2)),
    RestaurantTimeZone('Africa/Lusaka', Duration(hours: 2)),
    RestaurantTimeZone('Africa/Harare', Duration(hours: 2)),
    RestaurantTimeZone('Africa/Johannesburg', Duration(hours: 2)),
    RestaurantTimeZone('Africa/Brazzaville', Duration(hours: 1)),
    RestaurantTimeZone('Africa/Luanda', Duration(hours: 1)),
    RestaurantTimeZone('Africa/Kampala', Duration(hours: 3)),
    RestaurantTimeZone('Africa/Nairobi', Duration(hours: 3)),
    RestaurantTimeZone('Africa/Dar_es_Salaam', Duration(hours: 3)),
    RestaurantTimeZone('UTC', Duration.zero),
  ];

  /// Le nom, par exemple `Africa/Lubumbashi`.
  final String name;
  final Duration offset;

  /// Le fuseau de nom [name] (« Africa/Lubumbashi »), ou un décalage écrit
  /// « UTC+02:00 » ou « +02:00 » ; `null` si la valeur est illisible.
  static RestaurantTimeZone? fromName(String name) {
    final wanted = name.trim();
    for (final zone in known) {
      if (zone.name.toLowerCase() == wanted.toLowerCase()) {
        return zone;
      }
    }
    final match = RegExp(
      r'^(?:UTC)?([+-])(\d{1,2})(?::?(\d{2}))?$',
      caseSensitive: false,
    ).firstMatch(wanted);
    if (match == null) {
      return null;
    }
    final hours = int.parse(match.group(2)!);
    final minutes = int.parse(match.group(3) ?? '0');
    if (hours > 14 || minutes >= 60) {
      return null;
    }
    final sign = match.group(1) == '-' ? -1 : 1;
    final offset = Duration(hours: hours, minutes: minutes) * sign;
    return RestaurantTimeZone(_offsetLabel(offset), offset);
  }

  /// « UTC+02:00 ».
  String get offsetLabel => _offsetLabel(offset);

  static String _offsetLabel(Duration offset) {
    final minutes = offset.inMinutes.abs();
    String two(int value) => value.toString().padLeft(2, '0');
    return 'UTC${offset.isNegative ? '-' : '+'}'
        '${two(minutes ~/ 60)}:${two(minutes % 60)}';
  }

  /// L'heure qu'affiche une horloge du restaurant à l'instant [instant] :
  /// une date dont l'année, le jour, l'heure et les minutes sont ceux du
  /// restaurant, quel que soit le réglage du téléphone.
  DateTime wallTime(DateTime instant) => instant.toUtc().add(offset);

  /// L'inverse de [wallTime] : l'instant où les horloges du restaurant
  /// affichent l'année, le jour, l'heure et les minutes de [wall].
  DateTime instantAt(DateTime wall) => DateTime.utc(
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
  ).subtract(offset);

  /// Le décalage au format ISO 8601 : « +02:00 ».
  String get isoOffset => offsetLabel.substring(3);
}

/// Un mode de paiement accepté par le restaurant : son code pour l'API
/// (`especes`, `carte`, `mobile_money`) et son libellé affiché.
class PaymentModeOption {
  const PaymentModeOption(this.code, this.label);

  final String code;
  final String label;

  @override
  bool operator ==(Object other) =>
      other is PaymentModeOption && other.code == code && other.label == label;

  @override
  int get hashCode => Object.hash(code, label);
}

/// Les réglages d'affichage du restaurant.
class RestaurantSettings {
  const RestaurantSettings({
    this.name = defaultName,
    this.address = '',
    this.phone = '',
    this.currencyCode = 'USD',
    this.otherCurrencyCode = 'CDF',
    this.timeZoneName = 'Africa/Lubumbashi',
    this.paymentModes = defaultPaymentModes,
  });

  /// Lit les valeurs données au lancement (`flutter run`, `flutter build`).
  const RestaurantSettings.fromEnvironment()
    : name = defaultName,
      address = '',
      phone = '',
      currencyCode = const String.fromEnvironment(
        'RESTAURANT_CURRENCY',
        defaultValue: 'USD',
      ),
      otherCurrencyCode = const String.fromEnvironment(
        'RESTAURANT_OTHER_CURRENCY',
        defaultValue: 'CDF',
      ),
      timeZoneName = const String.fromEnvironment(
        'RESTAURANT_TIMEZONE',
        defaultValue: 'Africa/Lubumbashi',
      ),
      paymentModes = defaultPaymentModes;

  /// Lit la réponse de GET /restaurant (son objet `data`) :
  /// `{nom, adresse, telephone, devise, fuseau_horaire,
  /// modes_paiement: [{code, libelle}]}`.
  ///
  /// Chaque valeur absente ou illisible est prise dans [fallback] (le
  /// cache ou la configuration) : une devise inconnue de l'app, par
  /// exemple, ne doit pas tout bloquer. L'autre devise acceptée vient
  /// toujours de [fallback] : l'API ne la donne pas.
  factory RestaurantSettings.fromApi(
    Map<String, dynamic> json, {
    required RestaurantSettings fallback,
  }) {
    String? text(String key) {
      final value = json[key];
      return value is String && value.trim().isNotEmpty ? value.trim() : null;
    }

    final currency = text('devise');
    final timeZone = text('fuseau_horaire');
    final modes = <PaymentModeOption>[
      if (json['modes_paiement'] case final List<Object?> list)
        for (final item in list)
          if (item
              case {'code': final String code, 'libelle': final String label}
              when code.trim().isNotEmpty && label.trim().isNotEmpty)
            PaymentModeOption(code.trim(), label.trim()),
    ];
    return RestaurantSettings(
      name: text('nom') ?? fallback.name,
      address: text('adresse') ?? fallback.address,
      phone: text('telephone') ?? fallback.phone,
      currencyCode: currency != null && Currency.fromCode(currency) != null
          ? currency
          : fallback.currencyCode,
      otherCurrencyCode: fallback.otherCurrencyCode,
      timeZoneName:
          timeZone != null && RestaurantTimeZone.fromName(timeZone) != null
          ? timeZone
          : fallback.timeZoneName,
      paymentModes: modes.isEmpty ? fallback.paymentModes : modes,
    );
  }

  /// Le nom affiché quand l'API ne l'a pas encore donné.
  static const defaultName = 'Furaha Restaurant';

  /// Les modes de paiement acceptés par l'API (StorePaymentRequest), avec
  /// les libellés de son fichier config/restaurant.php.
  static const defaultPaymentModes = [
    PaymentModeOption('especes', 'Espèces'),
    PaymentModeOption('carte', 'Carte'),
    PaymentModeOption('mobile_money', 'Mobile money'),
  ];

  /// Le nom du restaurant (RESTAURANT_NAME du backend).
  final String name;

  /// L'adresse et le téléphone du restaurant (vides tant que l'API ne les
  /// a pas donnés).
  final String address;
  final String phone;

  /// Les modes de paiement proposés à la caisse, dans l'ordre de l'API.
  final List<PaymentModeOption> paymentModes;

  /// Le libellé du mode de paiement [code] (« Mobile money »), ou `null`
  /// si le restaurant ne le liste pas.
  String? paymentModeLabel(String code) {
    for (final mode in paymentModes) {
      if (mode.code == code) {
        return mode.label;
      }
    }
    return null;
  }

  /// RESTAURANT_CURRENCY : la devise des prix (celle de la base de
  /// données), USD ou CDF.
  final String currencyCode;

  /// RESTAURANT_OTHER_CURRENCY : l'autre devise acceptée à la caisse
  /// (vide : aucune).
  final String otherCurrencyCode;

  /// RESTAURANT_TIMEZONE : le fuseau horaire du restaurant.
  final String timeZoneName;

  Currency get currency => Currency.fromCode(currencyCode) ?? Currency.usd;

  /// L'autre devise acceptée, ou `null` (aucune, ou la même que celle des
  /// prix).
  Currency? get otherCurrency {
    final other = Currency.fromCode(otherCurrencyCode);
    return other == currency ? null : other;
  }

  RestaurantTimeZone get timeZone =>
      RestaurantTimeZone.fromName(timeZoneName) ??
      RestaurantTimeZone.lubumbashi;

  /// Les valeurs illisibles, en français. Liste vide si tout va bien.
  List<String> get problems => [
    if (Currency.fromCode(currencyCode) == null)
      'RESTAURANT_CURRENCY doit valoir USD ou CDF (valeur reçue : '
          '$currencyCode).',
    if (otherCurrencyCode.trim().isNotEmpty &&
        Currency.fromCode(otherCurrencyCode) == null)
      'RESTAURANT_OTHER_CURRENCY doit valoir USD, CDF ou rester vide '
          '(valeur reçue : $otherCurrencyCode).',
    if (RestaurantTimeZone.fromName(timeZoneName) == null)
      'RESTAURANT_TIMEZONE n’est pas un fuseau reconnu, par exemple '
          'Africa/Lubumbashi ou UTC+02:00 (valeur reçue : $timeZoneName).',
  ];

  @override
  bool operator ==(Object other) =>
      other is RestaurantSettings &&
      other.name == name &&
      other.address == address &&
      other.phone == phone &&
      other.currencyCode == currencyCode &&
      other.otherCurrencyCode == otherCurrencyCode &&
      other.timeZoneName == timeZoneName &&
      _sameModes(other.paymentModes, paymentModes);

  @override
  int get hashCode => Object.hash(
    name,
    address,
    phone,
    currencyCode,
    otherCurrencyCode,
    timeZoneName,
    Object.hashAll(paymentModes),
  );

  static bool _sameModes(List<PaymentModeOption> a, List<PaymentModeOption> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}

var _current = const RestaurantSettings.fromEnvironment();

/// Les réglages en vigueur, lus par les fonctions de mise en forme
/// (formatMoney, formatTime…), qui sont appelées partout sans accès à
/// Riverpod.
///
/// Au lancement : ceux de la configuration. Ensuite, RestaurantController
/// (lib/features/restaurant) les remplace par ceux du cache, puis de l'API,
/// avant l'ouverture des écrans du personnel. Ne pas les modifier ailleurs.
RestaurantSettings get restaurantSettings => _current;

/// Remplace les réglages en vigueur. Réservé à RestaurantController (et
/// aux tests, pour revenir aux valeurs de départ).
void applyRestaurantSettings(RestaurantSettings settings) {
  _current = settings;
}
