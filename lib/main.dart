import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/app.dart';
import 'package:furaha_restaurant/app/theme/theme_mode_controller.dart';
import 'package:furaha_restaurant/core/riverpod_retry.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/data/display_preferences_store.dart';
import 'package:furaha_restaurant/features/appels/application/call_sounds.dart';
import 'package:furaha_restaurant/features/appels/data/call_sounds_store.dart';
import 'package:furaha_restaurant/features/restaurant/application/restaurant_controller.dart';
import 'package:furaha_restaurant/features/restaurant/data/restaurant_cache.dart';
import 'package:material_ui/material_ui.dart';

/// Point d'entrée de l'app.
Future<void> main() async {
  // Nécessaire avant d'utiliser un plugin (ici shared_preferences) dans main.
  WidgetsFlutterBinding.ensureInitialized();

  // Lit le thème choisi avant le premier affichage, pour que l'écran
  // n'apparaisse pas d'abord dans le mauvais thème.
  final themeStore = SharedPreferencesThemeModeStore();
  final themeMode = await themeStore.load();

  // De même pour les présentations des listes (grille, cartes, liste…).
  final displayStore = SharedPreferencesDisplayStore();
  final displayPreferences = await displayStore.load();

  // Et le réglage « Sons des appels » : un appel reçu dès l'ouverture le
  // respecte déjà.
  final callSoundsStore = SharedPreferencesCallSoundsStore();
  final callSoundsEnabled = await callSoundsStore.load();

  // Et les derniers réglages du restaurant reçus de l'API (devise, fuseau,
  // modes de paiement) : utiles si le serveur ne répond pas au démarrage.
  final restaurantCache = SharedPreferencesRestaurantCache();
  final cachedRestaurant = await restaurantCache.load();

  runApp(
    // ProviderScope : le conteneur de Riverpod, qui garde l'état de tous
    // les providers de l'app.
    ProviderScope(
      // Pas de nouvel essai automatique en cas d'erreur : l'écran affiche le
      // message et un bouton « Réessayer », c'est l'utilisateur qui décide.
      retry: noAutomaticRetry,
      overrides: [
        themeModeStoreProvider.overrideWithValue(themeStore),
        initialThemeModeProvider.overrideWithValue(themeMode),
        displayPreferencesStoreProvider.overrideWithValue(displayStore),
        initialDisplayPreferencesProvider.overrideWithValue(displayPreferences),
        callSoundsStoreProvider.overrideWithValue(callSoundsStore),
        initialCallSoundsEnabledProvider.overrideWithValue(callSoundsEnabled),
        restaurantCacheProvider.overrideWithValue(restaurantCache),
        initialRestaurantDataProvider.overrideWithValue(cachedRestaurant),
      ],
      child: const FurahaApp(),
    ),
  );
}
