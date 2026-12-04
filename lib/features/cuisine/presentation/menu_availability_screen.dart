import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/widgets/account_button.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/menu/data/menu_repository.dart';
import 'package:furaha_restaurant/features/menu/domain/menu.dart';
import 'package:material_ui/material_ui.dart';

/// La disponibilité des plats : la cuisine signale un plat épuisé, et les
/// serveurs ne peuvent plus le commander (le menu QR le masque aussi).
class MenuAvailabilityScreen extends ConsumerStatefulWidget {
  const MenuAvailabilityScreen({super.key});

  @override
  ConsumerState<MenuAvailabilityScreen> createState() =>
      _MenuAvailabilityScreenState();
}

class _MenuAvailabilityScreenState
    extends ConsumerState<MenuAvailabilityScreen> {
  /// Disponibilités changées depuis le dernier chargement du menu.
  final _changed = <int, bool>{};

  /// Plats dont le changement est en cours d'envoi.
  final _sending = <int>{};

  @override
  Widget build(BuildContext context) {
    final menu = ref.watch(menuProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Disponibilité des plats'),
        actions: const [AccountButton()],
      ),
      body: AsyncValueView(
        value: menu,
        onRetry: () => ref.invalidate(menuProvider),
        data: (menu) => RefreshIndicator(
          onRefresh: () => runWithMessage(context, () async {
            final fresh = await ref.refresh(menuProvider.future);
            _changed.clear();
            return fresh;
          }),
          child: menu.items.isEmpty
              ? const EmptyListView(
                  icon: Icons.restaurant_menu,
                  message: 'Le menu est vide.',
                )
              : ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    for (final group in _groups(menu)) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(0, 16, 0, 4),
                        child: Text(
                          group.$1,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      for (final item in group.$2) _tile(item),
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  /// Les plats rangés par catégorie, dans l'ordre des catégories.
  List<(String, List<MenuItem>)> _groups(Menu menu) {
    final groups = <(String, List<MenuItem>)>[
      for (final category in menu.categories)
        (
          category.nom,
          [
            for (final item in menu.items)
              if (item.category?.id == category.id) item,
          ],
        ),
    ];
    final known = {for (final category in menu.categories) category.id};
    final others = [
      for (final item in menu.items)
        if (!known.contains(item.category?.id)) item,
    ];
    return [
      for (final group in groups)
        if (group.$2.isNotEmpty) group,
      if (others.isNotEmpty) ('Autres', others),
    ];
  }

  Widget _tile(MenuItem item) {
    final available = _changed[item.id] ?? item.disponible;
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(item.nom),
      subtitle: Text(
        available
            ? formatMoney(item.prix)
            : '${formatMoney(item.prix)} · Épuisé',
      ),
      value: available,
      onChanged: _sending.contains(item.id)
          ? null
          : (value) => _setAvailability(item, value),
    );
  }

  Future<void> _setAvailability(MenuItem item, bool available) async {
    setState(() {
      _sending.add(item.id);
      // Affiché tout de suite ; annulé si l'API refuse.
      _changed[item.id] = available;
    });
    try {
      final updated = await ref
          .read(menuRepositoryProvider)
          .setAvailability(item.id, disponible: available);
      if (mounted) {
        setState(() => _changed[item.id] = updated.disponible);
        showMessage(
          context,
          updated.disponible
              ? '${item.nom} est de nouveau disponible.'
              : '${item.nom} est signalé comme épuisé.',
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _changed[item.id] = item.disponible);
        showMessage(context, error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _sending.remove(item.id));
      }
    }
  }
}
