import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/shells/serveur_shell.dart';
import 'package:furaha_restaurant/app/shells/space_shell.dart';
import 'package:furaha_restaurant/features/commandes/application/orders_controllers.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Les onglets de l'espace Administration : bilan (tableau de bord),
/// commandes, menu, tables et comptes. Les appels s'ouvrent depuis le bilan
/// et depuis les notifications.
class AdminShell extends ConsumerWidget {
  const AdminShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final toValidate = ref.watch(pendingQrOrdersCountProvider).value ?? 0;
    return SpaceShell(
      navigationShell: navigationShell,
      destinations: [
        const NavigationDestination(
          icon: Icon(Icons.insights_outlined),
          selectedIcon: Icon(Icons.insights),
          label: 'Bilan',
        ),
        NavigationDestination(
          icon: CountBadge(
            count: toValidate,
            icon: Icons.receipt_long_outlined,
          ),
          selectedIcon: CountBadge(count: toValidate, icon: Icons.receipt_long),
          label: 'Commandes',
          tooltip: toValidate > 0 ? 'Commandes, $toValidate à valider' : null,
        ),
        const NavigationDestination(
          icon: Icon(Icons.restaurant_menu_outlined),
          selectedIcon: Icon(Icons.restaurant_menu),
          label: 'Menu',
        ),
        const NavigationDestination(
          icon: Icon(Icons.table_restaurant_outlined),
          selectedIcon: Icon(Icons.table_restaurant),
          label: 'Tables',
        ),
        const NavigationDestination(
          icon: Icon(Icons.group_outlined),
          selectedIcon: Icon(Icons.group),
          label: 'Comptes',
        ),
      ],
    );
  }
}
