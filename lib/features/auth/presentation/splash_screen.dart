import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Écran de démarrage : affiché pendant la vérification de la session
/// enregistrée, ou quand le serveur n'a pas pu être joint à ce moment-là.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final auth = ref.watch(authControllerProvider);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BrandLogo(height: 96),
                  const SizedBox(height: 24),
                  Text(
                    BrandTexts.appName,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 32),
                  if (auth is AuthStartupError) ...[
                    Icon(
                      Icons.cloud_off_outlined,
                      size: 40,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(height: 16),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        auth.message,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: () => unawaited(
                        ref
                            .read(authControllerProvider.notifier)
                            .restoreSession(),
                      ),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Réessayer'),
                    ),
                  ] else
                    const CircularProgressIndicator(
                      semanticsLabel: 'Vérification de la session',
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: const BrandFooterBand(),
    );
  }
}
