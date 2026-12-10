import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/shells/space_shell.dart';
import 'package:furaha_restaurant/features/appels/data/service_calls_repository.dart';
import 'package:furaha_restaurant/features/commandes/application/orders_controllers.dart';
import 'package:furaha_restaurant/features/reservations/data/reservations_repository.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Les onglets de l'espace Service en salle. Des pastilles comptent les
/// commandes QR à valider, les appels en attente et les réservations à
/// confirmer ; le temps réel les tient à jour.
class ServeurShell extends ConsumerWidget {
  const ServeurShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final qrOrders = ref.watch(pendingQrOrdersCountProvider).value ?? 0;
    final calls = ref.watch(pendingCallsCountProvider).value ?? 0;
    final reservations = ref.watch(pendingReservationsCountProvider).value ?? 0;
    return SpaceShell(
      navigationShell: navigationShell,
      destinations: [
        const NavigationDestination(
          icon: Icon(Icons.table_restaurant_outlined),
          selectedIcon: Icon(Icons.table_restaurant),
          label: 'Tables',
        ),
        NavigationDestination(
          icon: CountBadge(count: qrOrders, icon: Icons.receipt_long_outlined),
          selectedIcon: CountBadge(count: qrOrders, icon: Icons.receipt_long),
          label: 'Commandes',
          tooltip: qrOrders > 0 ? 'Commandes, $qrOrders à valider' : null,
        ),
        NavigationDestination(
          icon: CountBadge(count: calls, icon: Icons.notifications_outlined),
          selectedIcon: CountBadge(count: calls, icon: Icons.notifications),
          label: 'Appels',
          tooltip: calls > 0 ? 'Appels, $calls en attente' : null,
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
      ],
    );
  }
}

/// Une icône avec une pastille de nombre (cachée à zéro).
class CountBadge extends StatelessWidget {
  const CountBadge({super.key, required this.count, required this.icon});

  final int count;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Badge.count(
      count: count,
      isLabelVisible: count > 0,
      child: Icon(icon),
    );
  }
}
