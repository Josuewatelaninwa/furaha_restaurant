import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/widgets/account_button.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/app/widgets/status_pill.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/presentation/display_mode_button.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/tables/data/tables_repository.dart';
import 'package:furaha_restaurant/features/tables/domain/restaurant_table.dart';
import 'package:furaha_restaurant/features/tables/presentation/widgets/table_plan.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Les tables de la salle, en cartes (présentation d'origine), en liste ou
/// en plan. Toucher une table ouvre la prise de commande pour cette table ;
/// le bouton « À emporter » ouvre une commande sans table.
class TablesScreen extends ConsumerWidget {
  const TablesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final tables = ref.watch(tablesProvider);
    final mode = ref.watch(displayModeProvider(DisplayModule.tables));

    void open(RestaurantTable table) {
      if (user == null) {
        return;
      }
      context.push(
        AppRoutes.newTableOrder(
          user.role,
          tableId: table.id,
          numero: table.numero,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tables'),
        actions: const [
          DisplayModeButton(module: DisplayModule.tables),
          AccountButton(),
        ],
      ),
      floatingActionButton: user == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () =>
                  context.push(AppRoutes.newTakeawayOrder(user.role)),
              icon: const Icon(Icons.takeout_dining_outlined),
              label: const Text('À emporter'),
            ),
      body: AsyncValueView(
        value: tables,
        onRetry: () => ref.invalidate(tablesProvider),
        data: (tables) => RefreshIndicator(
          onRefresh: () =>
              runWithMessage(context, () => ref.refresh(tablesProvider.future)),
          child: tables.isEmpty
              ? const EmptyListView(
                  icon: Icons.table_restaurant_outlined,
                  message:
                      'Aucune table pour l’instant. L’administration les '
                      'ajoute depuis son espace.',
                )
              // Marge du bas : le bouton « À emporter » ne cache rien.
              : TablesView(
                  tables: tables,
                  mode: mode,
                  onTap: user == null ? null : open,
                ),
        ),
      ),
    );
  }
}

/// Les tables dans la présentation [mode] : la même action (toucher une
/// table) dans toutes les présentations.
class TablesView extends StatelessWidget {
  const TablesView({
    super.key,
    required this.tables,
    required this.mode,
    this.onTap,
  });

  final List<RestaurantTable> tables;
  final DisplayMode mode;
  final ValueChanged<RestaurantTable>? onTap;

  /// En bas, de la place pour le bouton flottant.
  static const _padding = EdgeInsets.fromLTRB(16, 8, 16, 96);

  @override
  Widget build(BuildContext context) {
    final onTap = this.onTap;
    VoidCallback? tapOf(RestaurantTable table) =>
        onTap == null ? null : () => onTap(table);
    return switch (mode) {
      DisplayMode.plan => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _padding,
        children: [TablePlan(tables: tables, onTap: onTap)],
      ),
      DisplayMode.list => ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _padding,
        itemCount: tables.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) =>
            TableListTile(table: tables[index], onTap: tapOf(tables[index])),
      ),
      _ => GridView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _padding,
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 200,
          mainAxisExtent: 128,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: tables.length,
        itemBuilder: (context, index) =>
            TableCard(table: tables[index], onTap: tapOf(tables[index])),
      ),
    };
  }
}

/// Une table en liste : numéro, nombre de places et état.
class TableListTile extends StatelessWidget {
  const TableListTile({super.key, required this.table, this.onTap});

  final RestaurantTable table;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.table_restaurant_outlined),
    title: Text('Table ${table.numero}'),
    subtitle: Text(table.capacite > 1 ? '${table.capacite} places' : '1 place'),
    trailing: TableStatusPill(table.statut),
    onTap: onTap,
  );
}

/// La carte d'une table : numéro, nombre de places et état.
class TableCard extends StatelessWidget {
  const TableCard({super.key, required this.table, this.onTap});

  final RestaurantTable table;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final places = table.capacite > 1
        ? '${table.capacite} places'
        : '${table.capacite} place';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Réduit le titre s'il est trop large (petits écrans, grands numéros),
              // au lieu de le couper sur deux lignes.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'Table ${table.numero}',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              Text(
                places,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              TableStatusPill(table.statut),
            ],
          ),
        ),
      ),
    );
  }
}
