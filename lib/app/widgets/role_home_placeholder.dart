import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:furaha_restaurant/app/widgets/theme_mode_selector.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:material_ui/material_ui.dart';

/// Accueil provisoire de chaque espace, en attendant ses vrais écrans.
///
/// Il permet déjà de vérifier la connexion, la redirection selon le rôle,
/// le choix du thème et la déconnexion. Chaque étape suivante le remplace
/// par les écrans du rôle concerné.
class RoleHomePlaceholder extends ConsumerWidget {
  const RoleHomePlaceholder({super.key, required this.role});

  final UserRole role;

  /// Étape du projet qui apporte les écrans de chaque espace.
  static String _stepFor(UserRole role) => switch (role) {
    UserRole.serveur => 'F2',
    UserRole.cuisinier => 'F4',
    UserRole.caissier => 'F5',
    UserRole.admin => 'F6',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final auth = ref.watch(authControllerProvider);
    final name = auth is AuthAuthenticated ? auth.user.name : '';

    return Scaffold(
      appBar: AppBar(
        title: const Text(BrandTexts.appName),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: BrandLogo(height: 28),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          children: [
            KickerLabel('Espace ${role.spaceLabel}'),
            const SizedBox(height: 8),
            TwoToneTitle(lead: 'Bonjour,', highlight: name),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Votre connexion fonctionne. Les écrans de cet espace '
                  'arrivent à l’étape ${_stepFor(role)} du projet.',
                  style: theme.textTheme.bodyLarge,
                ),
              ),
            ),
            const SizedBox(height: 32),
            Text('Thème de l’application', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            const ThemeModeSelector(),
            const SizedBox(height: 32),
            OutlinedButton.icon(
              onPressed: () =>
                  unawaited(ref.read(authControllerProvider.notifier).logout()),
              icon: const Icon(Icons.logout),
              label: const Text('Se déconnecter'),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const BrandFooterBand(),
    );
  }
}
