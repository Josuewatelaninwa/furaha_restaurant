import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:furaha_restaurant/app/widgets/media/user_avatar.dart';
import 'package:furaha_restaurant/app/widgets/theme_mode_selector.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Bouton « Mon compte » de la barre du haut : ouvre un volet avec le nom,
/// le choix du thème et la déconnexion.
class AccountButton extends StatelessWidget {
  const AccountButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Mon compte',
      icon: const Icon(Icons.account_circle_outlined),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => const AccountSheet(),
      ),
    );
  }
}

/// Le contenu du volet « Mon compte ».
class AccountSheet extends ConsumerWidget {
  const AccountSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final user = ref.watch(currentUserProvider);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (user != null) ...[
              KickerLabel('Espace ${user.role.spaceLabel}'),
              const SizedBox(height: 12),
              Row(
                children: [
                  UserAvatar(name: user.name, seed: user.id, size: 56),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.name, style: theme.textTheme.titleLarge),
                        Text(
                          user.email,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
            Text('Thème de l’application', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            const ThemeModeSelector(),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                unawaited(ref.read(authControllerProvider.notifier).logout());
              },
              icon: const Icon(Icons.logout),
              label: const Text('Se déconnecter'),
            ),
          ],
        ),
      ),
    );
  }
}
