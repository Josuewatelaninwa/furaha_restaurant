import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/config/app_config.dart';
import 'package:furaha_restaurant/core/config/restaurant_settings.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/restaurant/data/restaurant_cache.dart';
import 'package:furaha_restaurant/features/restaurant/data/restaurant_repository.dart';

/// Le cache utilisé par l'app. main.dart et les tests le remplacent.
final restaurantCacheProvider = Provider<RestaurantCache>(
  (ref) => SharedPreferencesRestaurantCache(),
);

/// Le cache lu au lancement (dans main.dart), avant le premier affichage :
/// les écrans démarrent directement avec les derniers réglages connus.
final initialRestaurantDataProvider = Provider<Map<String, dynamic>?>(
  (ref) => null,
);

/// Les réglages du restaurant (nom, coordonnées, devise, fuseau, modes de
/// paiement).
///
/// Au lancement : ceux du cache, sinon ceux de la configuration. Après
/// chaque connexion, [refresh] les remplace par ceux de l'API et met le
/// cache à jour. Chaque changement est aussi recopié dans
/// `restaurantSettings` (lib/core/config), que lisent les fonctions de mise
/// en forme des montants et des heures.
class RestaurantController extends Notifier<RestaurantSettings> {
  /// Au-delà, on garde les réglages actuels : la connexion ne doit pas
  /// attendre plus longtemps une information secondaire.
  static const timeout = Duration(seconds: 8);

  @override
  RestaurantSettings build() {
    final config = ref.watch(appConfigProvider).restaurant;
    final cached = ref.watch(initialRestaurantDataProvider);
    final settings = cached == null
        ? config
        : RestaurantSettings.fromApi(cached, fallback: config);
    applyRestaurantSettings(settings);
    return settings;
  }

  /// Lit GET /restaurant. Ne lève jamais d'erreur : si le serveur ne
  /// répond pas (réseau, délai, erreur), les réglages actuels restent
  /// (cache, ou configuration).
  Future<void> refresh() async {
    final Map<String, dynamic> data;
    try {
      data = await ref
          .read(restaurantRepositoryProvider)
          .fetch()
          .timeout(timeout);
    } on ApiException {
      return;
    } on TimeoutException {
      return;
    }
    if (!ref.mounted) {
      return;
    }
    // Une valeur illisible garde la valeur actuelle (voir fromApi).
    final settings = RestaurantSettings.fromApi(data, fallback: state);
    applyRestaurantSettings(settings);
    state = settings;
    await ref.read(restaurantCacheProvider).save(data);
  }
}

final restaurantSettingsProvider =
    NotifierProvider<RestaurantController, RestaurantSettings>(
      RestaurantController.new,
    );
