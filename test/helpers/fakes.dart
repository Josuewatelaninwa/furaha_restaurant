import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:furaha_restaurant/app/theme/theme_mode_controller.dart';
import 'package:furaha_restaurant/core/audio/sound_player.dart';
import 'package:furaha_restaurant/core/config/app_config.dart';
import 'package:furaha_restaurant/core/media/photo_picker.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/pdf/pdf_tools.dart';
import 'package:furaha_restaurant/core/realtime/realtime_client.dart';
import 'package:furaha_restaurant/core/storage/token_storage.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/data/display_preferences_store.dart';
import 'package:furaha_restaurant/features/appels/application/call_sounds.dart';
import 'package:furaha_restaurant/features/appels/data/call_sounds_store.dart';
import 'package:furaha_restaurant/features/tables/application/guest_wifi_controller.dart';
import 'package:furaha_restaurant/features/tables/data/guest_wifi_store.dart';
import 'package:furaha_restaurant/features/tables/domain/guest_wifi.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/restaurant/application/restaurant_controller.dart';
import 'package:furaha_restaurant/features/restaurant/data/restaurant_cache.dart';
import 'package:material_ui/material_ui.dart';

// Faux objets partagés par les tests. Ils remplacent le réseau et les
// stockages du téléphone : les tests sont rapides, et ne dépendent ni du
// backend ni d'un appareil.

/// Configuration valable pour les tests. Aucune requête ne part vraiment :
/// le [FakeServer] répond à la place du réseau.
const testConfig = AppConfig(apiBaseUrl: 'http://api.test/api/v1');

/// Instant fixe des tests : le 3 décembre 2026 à 9 h (UTC).
final testNow = DateTime.utc(2026, 12, 3, 9);

/// Session valable jusqu'à 21 h (12 h de validité, comme l'API).
final validSession = StoredSession(
  token: 'token-enregistre',
  expiresAt: DateTime.utc(2026, 12, 3, 21),
);

/// Session expirée depuis 8 h.
final expiredSession = StoredSession(
  token: 'token-expire',
  expiresAt: DateTime.utc(2026, 12, 3, 8),
);

/// Utilisateur au format de l'API (`/login` et `/me`).
Map<String, dynamic> userJson({
  int id = 1,
  String name = 'Amani Test',
  String email = 'amani@furaha.test',
  String role = 'serveur',
  bool actif = true,
  String? photoUrl,
}) => {
  'id': id,
  'name': name,
  'email': email,
  'role': role,
  'actif': actif,
  'photo_url': photoUrl,
};

/// Réponse de `POST /login` au format de l'API.
Map<String, dynamic> loginJson({String role = 'serveur', String? photoUrl}) => {
  'token': 'token-test',
  'expires_at': '2026-12-03T21:00:00+00:00',
  'user': userJson(role: role, photoUrl: photoUrl),
};

/// Faux stockage du token, en mémoire.
class FakeTokenStorage implements TokenStorage {
  FakeTokenStorage([this.session]);

  StoredSession? session;

  /// Simule un stockage chiffré en panne.
  bool failOnSave = false;

  @override
  Future<StoredSession?> read() async => session;

  @override
  Future<void> save(StoredSession value) async {
    if (failOnSave) {
      throw Exception('Stockage chiffré indisponible');
    }
    session = value;
  }

  @override
  Future<void> clear() async => session = null;
}

/// Faux stockage du thème, en mémoire.
class FakeThemeModeStore implements ThemeModeStore {
  ThemeMode? saved;

  @override
  Future<ThemeMode> load() async => saved ?? ThemeMode.system;

  @override
  Future<void> save(ThemeMode mode) async => saved = mode;
}

/// Réponse préparée pour le [FakeServer].
class FakeResponse {
  const FakeResponse(this.statusCode, [this.body, this.delay])
    : networkError = false;

  /// Simule un serveur injoignable (Wi-Fi coupé, serveur éteint).
  const FakeResponse.networkError()
    : statusCode = 0,
      body = null,
      delay = null,
      networkError = true;

  final int statusCode;
  final Object? body;

  /// Temps de réponse simulé (par défaut : immédiat).
  final Duration? delay;
  final bool networkError;
}

/// Faux serveur HTTP. Branché dans dio à la place du réseau, il renvoie les
/// réponses préparées avec [on] (ou calculées avec [onRequest]) et note
/// chaque requête reçue.
class FakeServer implements HttpClientAdapter {
  final _routes = <String, FakeResponse>{};
  final _handlers = <String, FakeResponse Function(RequestOptions request)>{};

  /// Toutes les requêtes reçues, dans l'ordre.
  final requests = <RequestOptions>[];

  /// Prépare la réponse à `METHODE /chemin`, par exemple `on('GET', '/me', …)`.
  void on(String method, String path, FakeResponse response) {
    _routes['$method $path'] = response;
  }

  /// Prépare une réponse qui dépend de la requête (par exemple de la page
  /// demandée).
  void onRequest(
    String method,
    String path,
    FakeResponse Function(RequestOptions request) respond,
  ) {
    _handlers['$method $path'] = respond;
  }

  /// Les requêtes reçues pour une route.
  List<RequestOptions> requestsTo(String method, String path) => [
    for (final request in requests)
      if (request.method == method && request.path == path) request,
  ];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final key = '${options.method} ${options.path}';
    final response =
        _handlers[key]?.call(options) ??
        _routes[key] ??
        const FakeResponse(404, {'message': 'Route inconnue du faux serveur.'});
    final delay = response.delay;
    if (delay != null) {
      await Future<void>.delayed(delay);
    }
    if (response.networkError) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'Faux serveur injoignable',
      );
    }
    final body = response.body;
    if (body is Uint8List) {
      // Un fichier (PDF) : renvoyé tel quel.
      return ResponseBody.fromBytes(
        body,
        response.statusCode,
        headers: {
          Headers.contentTypeHeader: ['application/pdf'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode(response.body ?? const <String, dynamic>{}),
      response.statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Les remplacements communs aux tests : configuration, faux serveur,
/// faux stockages et heure fixe.
List<Override> testOverrides({
  required FakeServer server,
  required FakeTokenStorage storage,
  FakeThemeModeStore? themeStore,
  AppConfig config = testConfig,
  FakeRealtimeClient? realtime,
  FakePdfTools? pdfTools,
  FakePhotoPicker? photoPicker,
  FakeDisplayStore? displayStore,
  FakeSoundPlayer? soundPlayer,
  FakeCallSoundsStore? callSoundsStore,
  FakeRestaurantCache? restaurantCache,
  bool soundNeedsUnlock = false,
}) {
  final display = displayStore ?? FakeDisplayStore();
  final sounds = callSoundsStore ?? FakeCallSoundsStore();
  final restaurant = restaurantCache ?? FakeRestaurantCache();
  return [
    appConfigProvider.overrideWithValue(config),
    httpClientAdapterProvider.overrideWithValue(server),
    tokenStorageProvider.overrideWithValue(storage),
    themeModeStoreProvider.overrideWithValue(
      themeStore ?? FakeThemeModeStore(),
    ),
    clockProvider.overrideWithValue(() => testNow),
    // Jamais de vraie connexion WebSocket dans les tests.
    realtimeClientFactoryProvider.overrideWithValue((_) => realtime),
    // Ni impression ni partage réels dans les tests.
    pdfToolsProvider.overrideWithValue(pdfTools ?? FakePdfTools()),
    // Ni galerie ni appareil photo réels dans les tests.
    photoPickerProvider.overrideWithValue(photoPicker ?? FakePhotoPicker()),
    // Les présentations : en mémoire, avec celles « déjà enregistrées ».
    displayPreferencesStoreProvider.overrideWithValue(display),
    initialDisplayPreferencesProvider.overrideWithValue(display.saved),
    // Le Wi-Fi des cartes QR : en mémoire.
    guestWifiStoreProvider.overrideWithValue(FakeGuestWifiStore()),
    // Aucun vrai son : le faux lecteur note les sons demandés.
    soundPlayerProvider.overrideWithValue(soundPlayer ?? FakeSoundPlayer()),
    // Le réglage « Sons des appels » : en mémoire, avec celui « déjà
    // enregistré ».
    callSoundsStoreProvider.overrideWithValue(sounds),
    initialCallSoundsEnabledProvider.overrideWithValue(sounds.saved),
    // Téléphone par défaut ; `true` simule un navigateur (son bloqué).
    soundNeedsUnlockProvider.overrideWithValue(soundNeedsUnlock),
    // Les informations du restaurant (GET /restaurant) : en mémoire, avec
    // celles « déjà enregistrées » lors d'une session précédente.
    restaurantCacheProvider.overrideWithValue(restaurant),
    initialRestaurantDataProvider.overrideWithValue(restaurant.saved),
  ];
}

/// Un faux cache des informations du restaurant, en mémoire.
class FakeRestaurantCache implements RestaurantCache {
  FakeRestaurantCache([this.saved]);

  /// Ce qui est « déjà enregistré » (l'objet `data` de GET /restaurant).
  Map<String, dynamic>? saved;

  @override
  Future<Map<String, dynamic>?> load() async => saved;

  @override
  Future<void> save(Map<String, dynamic> data) async => saved = data;
}

/// Un faux lecteur de sons : note les sons demandés, dans l'ordre.
class FakeSoundPlayer implements SoundPlayer {
  final played = <AppSound>[];

  @override
  Future<void> play(AppSound sound) async => played.add(sound);
}

/// Un faux stockage du réglage « Sons des appels », en mémoire.
class FakeCallSoundsStore implements CallSoundsStore {
  FakeCallSoundsStore({this.saved = true});

  bool saved;

  @override
  Future<bool> load() async => saved;

  @override
  Future<void> save({required bool enabled}) async => saved = enabled;
}

/// Un faux stockage du Wi-Fi des clients, en mémoire.
class FakeGuestWifiStore implements GuestWifiStore {
  GuestWifi saved = const GuestWifi();

  @override
  Future<GuestWifi> load() async => saved;

  @override
  Future<void> save(GuestWifi wifi) async => saved = wifi;
}

/// Un faux stockage des présentations : [saved] tient lieu de ce que
/// l'appareil avait déjà enregistré ; chaque enregistrement le met à jour.
class FakeDisplayStore implements DisplayPreferencesStore {
  FakeDisplayStore([this.saved = const DisplayPreferences()]);

  DisplayPreferences saved;

  @override
  Future<DisplayPreferences> load() async => saved;

  @override
  Future<void> saveUserChoice(
    int userId,
    DisplayModule module,
    DisplayMode? mode,
  ) async => saved = saved.withUserChoice(userId, module, mode);

  @override
  Future<void> saveRoleDefault(
    UserRole role,
    DisplayModule module,
    DisplayMode? mode,
  ) async => saved = saved.withRoleDefault(role, module, mode);
}

/// Une fausse galerie : renvoie [next] (ou lève [error]) et note les
/// sources demandées.
class FakePhotoPicker implements PhotoPicker {
  PickedPhoto? next;
  Object? error;
  final sources = <PhotoSource>[];

  /// Les réglages de réduction demandés à chaque ouverture.
  final settings = <PhotoPickSettings>[];

  @override
  Future<PickedPhoto?> pick(
    PhotoSource source, {
    PhotoPickSettings settings = PhotoPickSettings.dish,
  }) async {
    sources.add(source);
    this.settings.add(settings);
    if (error case final error?) {
      throw error;
    }
    return next;
  }
}

/// Une image PNG de 1 × 1 pixel (pour simuler une page de PDF).
final onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

/// Un faux PDF : le contenu importe peu, les outils PDF sont simulés.
final fakePdf = Uint8List.fromList(utf8.encode('%PDF-1.4 faux document'));

/// Faux outils PDF : notent ce qu'on leur demande.
class FakePdfTools implements PdfTools {
  final rasterized = <Uint8List>[];
  final printed = <String>[];
  final shared = <String>[];

  @override
  Future<List<Uint8List>> rasterize(Uint8List document) async {
    rasterized.add(document);
    return [onePixelPng];
  }

  @override
  Future<void> printDocument(
    Uint8List document, {
    required String name,
  }) async => printed.add(name);

  @override
  Future<void> share(Uint8List document, {required String filename}) async =>
      shared.add(filename);
}

/// Faux client temps réel : le test envoie lui-même les messages.
class FakeRealtimeClient implements RealtimeClient {
  final _events = StreamController<RealtimeEvent>.broadcast();
  final _status = StreamController<RealtimeStatus>.broadcast();
  var disposed = false;

  /// Simule un message du serveur Reverb.
  void emit(String name, Map<String, dynamic> data) =>
      _events.add(RealtimeEvent(name: name, data: data));

  void emitReconnected() => _events.add(RealtimeEvent.reconnected());

  void setStatus(RealtimeStatus status) => _status.add(status);

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  Stream<RealtimeStatus> get status => _status.stream;

  @override
  void dispose() => disposed = true;
}

// --- Données de l'API pour l'espace Service en salle -----------------------

/// Catégorie du menu au format de l'API.
Map<String, dynamic> categoryJson({int id = 1, String nom = 'Plats'}) => {
  'id': id,
  'nom': nom,
  'menu_items_count': 2,
};

/// Plat au format de l'API.
Map<String, dynamic> menuItemJson({
  int id = 1,
  String nom = 'Poulet braisé',
  num prix = 12.5,
  bool disponible = true,
  int categoryId = 1,
  String categoryNom = 'Plats',
  String? imageUrl,
}) => {
  'id': id,
  'nom': nom,
  'description': null,
  'prix': prix,
  'disponible': disponible,
  'image_url': imageUrl,
  'category': categoryJson(id: categoryId, nom: categoryNom),
};

/// Table au format de l'API ([qrUrl] : visible par l'admin seulement).
Map<String, dynamic> tableJson({
  int id = 1,
  int numero = 1,
  int capacite = 4,
  String statut = 'libre',
  String? qrUrl,
}) => {
  'id': id,
  'numero': numero,
  'capacite': capacite,
  'statut': statut,
  'qr_url': ?qrUrl,
};

/// Ligne de commande au format de l'API.
Map<String, dynamic> orderLineJson({
  int id = 100,
  int menuItemId = 1,
  String nom = 'Poulet braisé',
  int quantite = 2,
  num prixUnitaire = 12.5,
  String? note,
}) => {
  'id': id,
  'menu_item_id': menuItemId,
  'nom': nom,
  'quantite': quantite,
  'prix_unitaire': prixUnitaire,
  'sous_total': prixUnitaire * quantite,
  'note': note,
};

/// Commande au format de l'API (relations chargées, comme GET /orders).
Map<String, dynamic> orderJson({
  int id = 10,
  String type = 'sur_place',
  String statut = 'en_attente',
  String origine = 'serveur',
  String? nomClient,
  int? tableId = 1,
  int tableNumero = 1,
  List<Map<String, dynamic>>? items,
  num total = 25,
  num montantPaye = 0,
}) => {
  'id': id,
  'type': type,
  'statut': statut,
  'nom_client': nomClient,
  'origine': origine,
  'total': total,
  'montant_paye': montantPaye,
  'reste_a_payer': total - montantPaye,
  'table': tableId == null ? null : {'id': tableId, 'numero': tableNumero},
  'serveur': origine == 'qr' ? null : {'id': 1, 'nom': 'Amani Test'},
  'items': items ?? [orderLineJson()],
  'payments': <Object>[],
  'created_at': '2026-12-03T08:30:00.000000Z',
  'validated_at': null,
  'preparation_started_at': null,
  'ready_at': null,
  'served_at': null,
};

/// Liste paginée au format de Laravel.
Map<String, dynamic> pageJson(
  List<Map<String, dynamic>> data, {
  int currentPage = 1,
  int lastPage = 1,
}) => {
  'data': data,
  'links': <String, dynamic>{},
  'meta': {
    'current_page': currentPage,
    'last_page': lastPage,
    'per_page': 20,
    'total': data.length,
  },
};

/// Appel d'une table au format de l'API.
Map<String, dynamic> serviceCallJson({
  int id = 1,
  String type = 'serveur',
  String statut = 'en_attente',
  int tableNumero = 3,
  String? traiteParNom,
  String createdAt = '2026-12-03T08:55:00.000000Z',
}) => {
  'id': id,
  'type': type,
  'statut': statut,
  'table': {'id': tableNumero, 'numero': tableNumero},
  'traite_par': traiteParNom == null ? null : {'id': 1, 'nom': traiteParNom},
  'created_at': createdAt,
  'traite_at': statut == 'traite' ? '2026-12-03T08:58:00.000000Z' : null,
};

/// Réservation au format de l'API (ReservationResource) : heures du
/// restaurant avec leur décalage, créneau de 2 h, table `null` tant
/// qu'aucune n'est attribuée.
Map<String, dynamic> reservationJson({
  int id = 12,
  String nomClient = 'Awa Mukendi',
  String telephone = '+243 990 000 111',
  String dateHeure = '2026-12-03T19:30:00+02:00',
  String finPrevue = '2026-12-03T21:30:00+02:00',
  int nombrePersonnes = 4,
  String? note = 'Anniversaire',
  String statut = 'demandee',
  String origine = 'qr',
  int? tableId,
  int? tableNumero,
}) => {
  'id': id,
  'nom_client': nomClient,
  'telephone': telephone,
  'date_heure': dateHeure,
  'fin_prevue': finPrevue,
  'nombre_personnes': nombrePersonnes,
  'note': note,
  'statut': statut,
  'origine': origine,
  'table': tableId == null
      ? null
      : {'id': tableId, 'numero': tableNumero ?? tableId},
  'created_at': '2026-12-03T08:00:00.000000Z',
};

/// Informations du restaurant au format de l'API (`data` de GET
/// /restaurant, RestaurantController du backend).
Map<String, dynamic> restaurantJson({
  String nom = 'Furaha Lubumbashi',
  String adresse = 'Avenue Kasaï 12, Lubumbashi',
  String telephone = '+243 990 000 000',
  String devise = 'CDF',
  String fuseauHoraire = 'Africa/Lubumbashi',
  List<Map<String, String>> modesPaiement = const [
    {'code': 'especes', 'libelle': 'Cash'},
    {'code': 'mobile_money', 'libelle': 'M-Pesa'},
  ],
}) => {
  'nom': nom,
  'adresse': adresse,
  'telephone': telephone,
  'devise': devise,
  'fuseau_horaire': fuseauHoraire,
  'modes_paiement': modesPaiement,
};

/// Paiement au format de l'API (POST /orders/{id}/payments).
Map<String, dynamic> paymentJson({
  int id = 1,
  int orderId = 10,
  num montant = 25,
  String mode = 'especes',
  num? rendu,
}) => {
  'id': id,
  'order_id': orderId,
  'montant': montant,
  'mode': mode,
  'caissier': {'id': 2, 'nom': 'Bahati Caisse'},
  'paid_at': '2026-12-03T09:00:00.000000Z',
  'rendu': ?rendu,
};

// --- Données de l'API pour l'espace Administration -------------------------

/// Réponse de GET /stats/summary.
Map<String, dynamic> statsSummaryJson({
  num chiffreAffaires = 125000,
  int nombreCommandes = 42,
  num? variationChiffreAffaires = 12.5,
  num? variationNombreCommandes = -5,
}) => {
  'data': {
    'date_from': '2026-12-03',
    'date_to': '2026-12-03',
    'chiffre_affaires': chiffreAffaires,
    'nombre_commandes': nombreCommandes,
    'panier_moyen': 2976.19,
    'commandes_par_statut': {'payee': 40, 'annulee': 2},
    'commandes_par_type': {'sur_place': 30, 'emporter': 12},
    'taux_annulation': 4.5,
    'tables_occupees': 3,
    'nombre_tables': 12,
    'variation': {
      'chiffre_affaires': variationChiffreAffaires,
      'nombre_commandes': variationNombreCommandes,
    },
  },
};

/// Réponse de GET /stats/sales-by-day : une vente par jour, à partir du
/// 27 novembre 2026 (7 jours jusqu'au 3 décembre).
Map<String, dynamic> salesByDayJson(List<num> amounts) => {
  'data': {
    'date_from': '2026-11-27',
    'date_to': '2026-12-03',
    'ventes': [
      for (final (index, amount) in amounts.indexed)
        {
          'date':
              '2026-${DateTime(2026, 11, 27 + index).month.toString().padLeft(2, '0')}-'
              '${DateTime(2026, 11, 27 + index).day.toString().padLeft(2, '0')}',
          'chiffre_affaires': amount,
          'nombre_commandes': amount == 0 ? 0 : 3,
        },
    ],
  },
};

/// Réponse de GET /stats/top-items.
Map<String, dynamic> topItemsJson() => {
  'data': {
    'date_from': '2026-12-03',
    'date_to': '2026-12-03',
    'plats': [
      {
        'menu_item_id': 1,
        'nom': 'Poulet braisé',
        'quantite_totale': 12,
        'chiffre_affaires': 150,
      },
      {
        'menu_item_id': 2,
        'nom': 'Jus de gingembre',
        'quantite_totale': 1,
        'chiffre_affaires': 3,
      },
    ],
  },
};
