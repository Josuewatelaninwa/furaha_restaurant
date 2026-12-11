import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:furaha_restaurant/app/widgets/theme_mode_selector.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/appels/application/call_sounds.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/profil/presentation/profile_photo_editor.dart';
import 'package:furaha_restaurant/features/restaurant/application/restaurant_controller.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Bouton « Mon compte » de la barre du haut : ouvre un volet avec le nom,
/// la photo de profil, le choix du thème, les présentations et la
/// déconnexion.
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
    final hasChoices =
        user != null &&
        ref.watch(displayPreferencesProvider).hasChoices(user.id);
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
              // L'avatar et les boutons pour changer ou retirer sa photo
              // (POST et DELETE /me/photo, tous les rôles).
              ProfilePhotoEditor(
                account: user,
                details: Column(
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
              const SizedBox(height: 24),
            ],
            Text('Thème de l’application', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            const ThemeModeSelector(),
            // Sons des appels : seulement pour les rôles qui reçoivent les
            // appels des tables (pas la cuisine).
            if (user != null && AppRoutes.rolesWithCalls.contains(user.role))
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.notifications_active_outlined),
                title: const Text('Sons des appels'),
                subtitle: const Text(
                  'Un son quand une table appelle un serveur ou demande '
                  'l’addition. Réglage retenu sur cet appareil.',
                ),
                value: ref.watch(callSoundsEnabledProvider),
                onChanged: (enabled) => unawaited(
                  ref
                      .read(callSoundsEnabledProvider.notifier)
                      .setEnabled(enabled: enabled),
                ),
              ),
            const SizedBox(height: 24),
            Text('Présentation des listes', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Le bouton de présentation, en haut de chaque liste, change sa '
              'disposition (grille, cartes, liste…). Vos choix sont retenus '
              'sur cet appareil, même après une déconnexion.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              enabled: hasChoices,
              leading: const Icon(Icons.restart_alt),
              title: const Text('Revenir aux présentations par défaut'),
              onTap: () {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.of(context).pop();
                unawaited(
                  ref.read(displayPreferencesProvider.notifier).resetMine(),
                );
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(
                      content: Text('Présentations par défaut rétablies.'),
                    ),
                  );
              },
            ),
            if (user?.role == UserRole.admin)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.tune),
                title: const Text('Présentations par défaut de l’équipe'),
                subtitle: const Text('Pour chaque espace'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  final router = GoRouter.of(context);
                  Navigator.of(context).pop();
                  unawaited(
                    router.push(AppRoutes.displayDefaults(UserRole.admin)),
                  );
                },
              ),
            const SizedBox(height: 16),
            const RestaurantInfo(),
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

/// Les réglages du restaurant utilisés par l'app : nom, adresse, téléphone,
/// devise des prix, autre devise acceptée, fuseau horaire et modes de
/// paiement (voir RestaurantController : API, sinon cache, sinon
/// configuration).
class RestaurantInfo extends ConsumerWidget {
  const RestaurantInfo({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(restaurantSettingsProvider);
    final currency = settings.currency;
    final other = settings.otherCurrency;
    final zone = settings.timeZone;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: secondary)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(settings.name, style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        if (settings.address.isNotEmpty)
          line(Icons.place_outlined, settings.address),
        if (settings.phone.isNotEmpty)
          line(Icons.call_outlined, settings.phone),
        line(
          Icons.payments_outlined,
          'Prix en ${currency.name} (${currency.symbol})',
        ),
        if (other != null)
          line(
            Icons.currency_exchange,
            'Autre devise acceptée$nbsp: ${other.name} (${other.symbol})',
          ),
        line(
          Icons.schedule,
          'Heures du restaurant$nbsp: ${zone.name} (${zone.offsetLabel})',
        ),
        if (settings.paymentModes.isNotEmpty)
          line(
            Icons.point_of_sale_outlined,
            'Paiements acceptés$nbsp: '
            '${settings.paymentModes.map((mode) => mode.label).join(', ')}',
          ),
      ],
    );
  }
}
