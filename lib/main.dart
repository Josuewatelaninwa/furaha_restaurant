import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/app.dart';
import 'package:furaha_restaurant/app/theme/theme_mode_controller.dart';
import 'package:furaha_restaurant/core/riverpod_retry.dart';
import 'package:material_ui/material_ui.dart';

/// Point d'entrée de l'app.
Future<void> main() async {
  // Nécessaire avant d'utiliser un plugin (ici shared_preferences) dans main.
  WidgetsFlutterBinding.ensureInitialized();

  // Lit le thème choisi avant le premier affichage, pour que l'écran
  // n'apparaisse pas d'abord dans le mauvais thème.
  final themeStore = SharedPreferencesThemeModeStore();
  final themeMode = await themeStore.load();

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
      ],
      child: const FurahaApp(),
    ),
  );
}
