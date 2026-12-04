import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/shells/serveur_shell.dart';
import 'package:furaha_restaurant/app/shells/space_shell.dart';
import 'package:furaha_restaurant/features/appels/data/service_calls_repository.dart';
import 'package:furaha_restaurant/features/commandes/application/orders_controllers.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Les onglets de l'espace Caisse : commandes à encaisser, appels (dont
/// les demandes d'addition) et journal de caisse.
class CaisseShell extends ConsumerWidget {
  const CaisseShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final toCollect = ref.watch(servedOrdersCountProvider).value ?? 0;
    final calls = ref.watch(pendingCallsCountProvider).value ?? 0;
    return SpaceShell(
      navigationShell: navigationShell,
      destinations: [
        NavigationDestination(
          icon: CountBadge(
            count: toCollect,
            icon: Icons.point_of_sale_outlined,
          ),
          selectedIcon: CountBadge(count: toCollect, icon: Icons.point_of_sale),
          label: 'Encaisser',
          tooltip: toCollect > 0 ? 'Encaisser, $toCollect commandes' : null,
        ),
        NavigationDestination(
          icon: CountBadge(count: calls, icon: Icons.notifications_outlined),
          selectedIcon: CountBadge(count: calls, icon: Icons.notifications),
          label: 'Appels',
          tooltip: calls > 0 ? 'Appels, $calls en attente' : null,
        ),
        const NavigationDestination(
          icon: Icon(Icons.bar_chart_outlined),
          selectedIcon: Icon(Icons.bar_chart),
          label: 'Journal',
        ),
      ],
    );
  }
}
