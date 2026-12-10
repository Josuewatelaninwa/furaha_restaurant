import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/shells/serveur_shell.dart';
import 'package:furaha_restaurant/app/shells/space_shell.dart';
import 'package:furaha_restaurant/features/commandes/application/orders_controllers.dart';
import 'package:furaha_restaurant/features/reservations/data/reservations_repository.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Les onglets de l'espace Administration : bilan (tableau de bord),
/// commandes, réservations, menu, tables et comptes. Les appels s'ouvrent
/// depuis le bilan et depuis les notifications.
///
/// Six onglets ne laissent que 60 pixels chacun sur un téléphone de 360 :
/// « Réservations » ou « Commandes » n'y tiennent pas. Sous 600 pixels de
/// large, la barre ne montre donc que les icônes et les pastilles (le nom
/// s'affiche en bulle par un appui long) ; les noms restent visibles sur
/// tablette.
class AdminShell extends ConsumerWidget {
  const AdminShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final toValidate = ref.watch(pendingQrOrdersCountProvider).value ?? 0;
    final reservations = ref.watch(pendingReservationsCountProvider).value ?? 0;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    return SpaceShell(
      navigationShell: navigationShell,
      labelBehavior: narrow
          ? NavigationDestinationLabelBehavior.alwaysHide
          : NavigationDestinationLabelBehavior.alwaysShow,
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
        NavigationDestination(
          icon: CountBadge(
            count: reservations,
            icon: Icons.event_note_outlined,
          ),
          selectedIcon: CountBadge(count: reservations, icon: Icons.event_note),
          label: 'Réservations',
          tooltip: reservations > 0
              ? 'Réservations, $reservations à confirmer'
              : null,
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
