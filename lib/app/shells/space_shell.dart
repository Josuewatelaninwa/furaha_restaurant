import 'package:furaha_restaurant/app/realtime_scope.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// La structure d'un espace avec des onglets en bas de l'écran (Tables,
/// Commandes…).
///
/// go_router garde chaque onglet en mémoire (`StatefulShellRoute`) : on
/// retrouve la liste là où on l'avait laissée en changeant d'onglet.
class SpaceShell extends StatelessWidget {
  const SpaceShell({
    super.key,
    required this.navigationShell,
    required this.destinations,
    this.labelBehavior,
  });

  final StatefulNavigationShell navigationShell;
  final List<NavigationDestination> destinations;

  /// Affichage des noms des onglets (par défaut : toujours visibles).
  final NavigationDestinationLabelBehavior? labelBehavior;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Visible seulement si la connexion temps réel est perdue.
          const RealtimeStatusBanner(),
          NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            destinations: destinations,
            labelBehavior: labelBehavior,
            // Toucher l'onglet déjà ouvert ramène à son premier écran.
            onDestinationSelected: (index) => navigationShell.goBranch(
              index,
              initialLocation: index == navigationShell.currentIndex,
            ),
          ),
        ],
      ),
    );
  }
}
