import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/realtime_scope.dart';
import 'package:furaha_restaurant/app/router.dart';
import 'package:furaha_restaurant/app/theme/app_theme.dart';
import 'package:furaha_restaurant/app/theme/theme_mode_controller.dart';
import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:furaha_restaurant/app/widgets/config_error_screen.dart';
import 'package:furaha_restaurant/core/config/app_config.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/restaurant/application/restaurant_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Le widget racine de l'app.
class FurahaApp extends ConsumerStatefulWidget {
  const FurahaApp({super.key});

  @override
  ConsumerState<FurahaApp> createState() => _FurahaAppState();
}

class _FurahaAppState extends ConsumerState<FurahaApp> {
  /// Prévient quand l'app revient au premier plan.
  late final AppLifecycleListener _lifecycle;

  static const _french = Locale('fr');

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      // Retour au premier plan : on revérifie la session (compte désactivé
      // ou token expiré pendant que l'app était en arrière-plan).
      onResume: () =>
          unawaited(ref.read(authControllerProvider.notifier).refreshSession()),
    );
    if (ref.read(appConfigProvider).isValid) {
      // On attend la fin du premier affichage : Riverpod interdit de modifier
      // un état pendant la construction des widgets.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(ref.read(authControllerProvider.notifier).restoreSession());
        }
      });
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final themeMode = ref.watch(themeModeControllerProvider);
    // Construit les réglages du restaurant dès le lancement (cache, sinon
    // configuration) : les montants et les heures sont justes dès le
    // premier écran. Voir RestaurantController.
    ref.watch(restaurantSettingsProvider);

    if (!config.isValid) {
      return MaterialApp(
        title: BrandTexts.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeMode,
        locale: _french,
        supportedLocales: const [_french],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ConfigErrorScreen(problems: config.problems),
      );
    }

    return MaterialApp.router(
      title: BrandTexts.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      // Système (suit le téléphone), Clair ou Sombre : voir ThemeModeSelector.
      themeMode: themeMode,
      // Textes des composants Material en français (boutons des boîtes de
      // dialogue, sélecteur de date, infobulles…).
      locale: _french,
      supportedLocales: const [_french],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
      // Au-dessus de toutes les pages : le temps réel reste écouté quel que
      // soit l'écran ouvert.
      builder: (context, child) =>
          RealtimeScope(child: child ?? const SizedBox.shrink()),
    );
  }
}
