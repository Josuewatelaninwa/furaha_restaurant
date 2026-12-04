import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/presentation/display_mode_button.dart';
import 'package:furaha_restaurant/features/affichage/presentation/layouts.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/commandes/application/orders_controllers.dart';
import 'package:furaha_restaurant/features/commandes/data/orders_repository.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';
import 'package:furaha_restaurant/features/commandes/domain/order_draft.dart';
import 'package:furaha_restaurant/features/menu/data/menu_repository.dart';
import 'package:furaha_restaurant/features/menu/domain/menu.dart';
import 'package:furaha_restaurant/features/menu/presentation/widgets/dish_views.dart';
import 'package:furaha_restaurant/features/menu/presentation/widgets/menu_images.dart';
import 'package:furaha_restaurant/features/tables/data/tables_repository.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Ce que prépare l'écran de saisie : une nouvelle commande (pour une table
/// ou à emporter) ou la modification des plats d'une commande existante.
sealed class OrderEditorTarget {
  const OrderEditorTarget();

  /// Lit les paramètres de l'adresse : `?table=3&numero=4` ou `?emporter=1`.
  /// Renvoie `null` s'ils sont incomplets.
  static OrderEditorTarget? fromQuery(Map<String, String> query) {
    if (query['emporter'] == '1') {
      return const NewTakeawayOrder();
    }
    final tableId = int.tryParse(query['table'] ?? '');
    final numero = int.tryParse(query['numero'] ?? '');
    if (tableId == null || numero == null) {
      return null;
    }
    return NewTableOrder(tableId: tableId, numero: numero);
  }
}

final class NewTableOrder extends OrderEditorTarget {
  const NewTableOrder({required this.tableId, required this.numero});

  final int tableId;
  final int numero;
}

final class NewTakeawayOrder extends OrderEditorTarget {
  const NewTakeawayOrder();
}

final class EditOrderItems extends OrderEditorTarget {
  const EditOrderItems(this.orderId);

  final int orderId;
}

/// La prise de commande : deux onglets, « Menu » pour choisir les plats et
/// « Panier » pour vérifier, ajouter des notes et envoyer.
///
/// Le panier ([OrderDraft]) vit dans l'état de cet écran : il disparaît
/// quand on quitte l'écran, ce qui est voulu.
class OrderEditorScreen extends ConsumerStatefulWidget {
  const OrderEditorScreen({super.key, required this.target});

  final OrderEditorTarget target;

  @override
  ConsumerState<OrderEditorScreen> createState() => _OrderEditorScreenState();
}

class _OrderEditorScreenState extends ConsumerState<OrderEditorScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  final _search = TextEditingController();
  final _clientName = TextEditingController();

  var _draft = const OrderDraft();

  /// Vrai dès que le panier a été modifié (pour prévenir avant de quitter).
  var _dirty = false;
  int? _categoryId;
  var _query = '';
  var _submitting = false;
  String? _submitError;
  String? _clientNameError;

  /// En modification : la commande telle que l'API la renvoie.
  Future<Order>? _existing;

  @override
  void initState() {
    super.initState();
    if (widget.target case EditOrderItems(:final orderId)) {
      _existing = _loadExisting(orderId);
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _search.dispose();
    _clientName.dispose();
    super.dispose();
  }

  /// Recharge la commande depuis l'API (pour partir de son état actuel),
  /// puis remplit le panier avec ses plats.
  Future<Order> _loadExisting(int orderId) async {
    final order = await ref.read(ordersRepositoryProvider).get(orderId);
    if (mounted) {
      setState(() => _draft = OrderDraft.fromOrder(order));
    }
    return order;
  }

  void _change(OrderDraft Function(OrderDraft draft) update) {
    setState(() {
      _draft = update(_draft);
      _dirty = true;
      _submitError = null;
    });
  }

  String get _title => switch (widget.target) {
    NewTableOrder(:final numero) => 'Table $numero',
    NewTakeawayOrder() => 'À emporter',
    EditOrderItems(:final orderId) => 'Commande n°$nbsp$orderId',
  };

  String get _submitLabel =>
      widget.target is EditOrderItems ? 'Enregistrer' : 'Envoyer en cuisine';

  @override
  Widget build(BuildContext context) {
    final menu = ref.watch(menuProvider);
    return PopScope<Object?>(
      canPop: !_dirty || _submitting,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) {
          return;
        }
        if (await _confirmLeave() && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_title),
          actions: const [DisplayModeButton(module: DisplayModule.menuItems)],
          bottom: TabBar(
            controller: _tabs,
            tabs: [
              const Tab(text: 'Menu'),
              Tab(text: 'Panier (${_draft.itemCount})'),
            ],
          ),
        ),
        body: AsyncValueView(
          value: menu,
          onRetry: () => ref.invalidate(menuProvider),
          data: (menu) => _existing == null
              ? _tabsView(menu)
              : FutureBuilder<Order>(
                  future: _existing,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: MessageView(
                          icon: Icons.cloud_off_outlined,
                          message: errorMessageOf(snapshot.error!),
                          actionLabel: 'Réessayer',
                          onAction: _retryExisting,
                        ),
                      );
                    }
                    final order = snapshot.data;
                    if (order == null) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (!order.canEditItems) {
                      return const Center(
                        child: MessageView(
                          icon: Icons.lock_outline,
                          message:
                              'Cette commande n’est plus modifiable : la '
                              'cuisine l’a déjà prise en charge.',
                        ),
                      );
                    }
                    return _tabsView(menu);
                  },
                ),
        ),
        bottomNavigationBar: _draft.isEmpty ? null : _bottomBar(context),
      ),
    );
  }

  void _retryExisting() {
    if (widget.target case EditOrderItems(:final orderId)) {
      setState(() => _existing = _loadExisting(orderId));
    }
  }

  Widget _tabsView(Menu menu) =>
      TabBarView(controller: _tabs, children: [_menuTab(menu), _cartTab()]);

  // --- Onglet Menu ---------------------------------------------------------

  Widget _menuTab(Menu menu) {
    final items = _visibleItems(menu);
    final mode = ref.watch(displayModeProvider(DisplayModule.menuItems));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            controller: _search,
            onChanged: (value) => setState(() => _query = value),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Rechercher un plat',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Effacer la recherche',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
        ),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            children: [
              _categoryChip('Tout', null),
              for (final category in menu.categories)
                _categoryChip(category.nom, category.id),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const SingleChildScrollView(
                  child: MessageView(
                    icon: Icons.restaurant_menu,
                    message: 'Aucun plat ne correspond.',
                  ),
                )
              : GroupedCollection(
                  layout: switch (mode) {
                    DisplayMode.grid => CollectionLayout.grid,
                    DisplayMode.cards => CollectionLayout.cards,
                    _ => CollectionLayout.list,
                  },
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  groups: [
                    CollectionGroup(
                      children: [
                        for (final item in items) _menuEntry(item, mode),
                      ],
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  /// Un plat du menu dans la présentation [mode]. Partout, les mêmes
  /// gestes : toucher le plat l'ajoute au panier, les boutons + et −
  /// changent la quantité, toucher la photo l'agrandit.
  Widget _menuEntry(MenuItem item, DisplayMode mode) {
    final quantity = _draft.quantityOf(item.id);
    void add() => _change((draft) => draft.add(item));
    void remove() => _change((draft) => draft.decrement(item.id));
    if (mode != DisplayMode.grid && mode != DisplayMode.cards) {
      return _MenuItemTile(
        item: item,
        quantity: quantity,
        onAdd: add,
        onRemove: remove,
      );
    }
    final action = _MenuItemAction(
      item: item,
      quantity: quantity,
      onAdd: add,
      onRemove: remove,
    );
    final onTap = item.disponible && quantity < OrderDraft.maxQuantity
        ? add
        : null;
    return mode == DisplayMode.grid
        ? DishGridTile(
            item: item,
            available: item.disponible,
            action: action,
            onTap: onTap,
          )
        : DishCard(
            item: item,
            available: item.disponible,
            action: action,
            onTap: onTap,
          );
  }

  Widget _categoryChip(String label, int? categoryId) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: _categoryId == categoryId,
      onSelected: (_) => setState(() => _categoryId = categoryId),
    ),
  );

  List<MenuItem> _visibleItems(Menu menu) {
    final query = normalizeForSearch(_query.trim());
    return [
      for (final item in menu.items)
        if ((_categoryId == null || item.category?.id == _categoryId) &&
            (query.isEmpty || normalizeForSearch(item.nom).contains(query)))
          item,
    ];
  }

  // --- Onglet Panier -------------------------------------------------------

  Widget _cartTab() {
    final theme = Theme.of(context);
    final error = _submitError;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (_draft.isEmpty)
          const MessageView(
            icon: Icons.shopping_basket_outlined,
            message:
                'Le panier est vide. Ajoutez des plats depuis l’onglet Menu.',
          ),
        for (final line in _draft.lines)
          _CartLineTile(
            line: line,
            onIncrement: () =>
                _change((draft) => draft.increment(line.menuItemId)),
            onDecrement: () =>
                _change((draft) => draft.decrement(line.menuItemId)),
            onEditNote: () => _editNote(line),
          ),
        if (!_draft.isEmpty) ...[
          const Divider(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Total indicatif',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Text(
                formatMoney(_draft.total),
                style: theme.textTheme.titleMedium,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Le total définitif est calculé à l’envoi, avec les prix du jour.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (widget.target is NewTakeawayOrder) ...[
          const SizedBox(height: 24),
          TextField(
            controller: _clientName,
            maxLength: 100,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) {
              if (_clientNameError != null) {
                setState(() => _clientNameError = null);
              }
            },
            decoration: InputDecoration(
              labelText: 'Nom du client',
              errorText: _clientNameError,
            ),
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: 16),
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                error,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onErrorContainer,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _editNote(DraftLine line) async {
    final controller = TextEditingController(text: line.note);
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(line.nom),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: OrderDraft.maxNoteLength,
          maxLines: 3,
          minLines: 1,
          decoration: const InputDecoration(
            labelText: 'Note pour la cuisine',
            hintText: 'Sans piment, bien cuit…',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note != null && mounted) {
      _change((draft) => draft.setNote(line.menuItemId, note));
    }
  }

  // --- Barre du bas et envoi ---------------------------------------------

  Widget _bottomBar(BuildContext context) {
    final theme = Theme.of(context);
    final count = _draft.itemCount;
    return Material(
      color: theme.colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$count ${count > 1 ? 'articles' : 'article'}',
                      style: theme.textTheme.bodyMedium,
                    ),
                    Text(
                      formatMoney(_draft.total),
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Text(_submitLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final user = ref.read(currentUserProvider);
    if (user == null || _draft.isEmpty || _submitting) {
      return;
    }
    final target = widget.target;
    final clientName = _clientName.text.trim();
    if (target is NewTakeawayOrder && clientName.isEmpty) {
      setState(() => _clientNameError = 'Indiquez le nom du client.');
      _tabs.animateTo(1);
      return;
    }

    setState(() {
      _submitting = true;
      _submitError = null;
      _clientNameError = null;
    });
    final repository = ref.read(ordersRepositoryProvider);
    final items = _draft.toPayload();
    try {
      final order = switch (target) {
        NewTableOrder(:final tableId) => await repository.create(
          type: OrderType.surPlace,
          tableId: tableId,
          items: items,
        ),
        NewTakeawayOrder() => await repository.create(
          type: OrderType.emporter,
          nomClient: clientName,
          items: items,
        ),
        EditOrderItems(:final orderId) => await repository.updateItems(
          orderId,
          items,
        ),
      };
      if (!mounted) {
        return;
      }
      ref
        ..invalidate(ordersListProvider)
        ..invalidate(tablesProvider);
      setState(() {
        _dirty = false;
        _submitting = false;
      });
      if (target is EditOrderItems) {
        ref.read(orderDetailProvider(order.id).notifier).replace(order);
        showMessage(context, 'Commande modifiée.');
        context.pop();
      } else {
        showMessage(context, 'Commande envoyée en cuisine.');
        context.go(AppRoutes.order(user.role, order.id));
      }
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _submitting = false;
        _clientNameError = error.fieldError('nom_client');
        _submitError = _describe(error);
      });
      _tabs.animateTo(1);
      if (error.fieldErrors.containsKey('items')) {
        // Un plat a pu être épuisé entre-temps : on recharge le menu.
        ref.invalidate(menuProvider);
      }
    }
  }

  /// Le texte d'erreur du panier. Pour une erreur de validation (422), on
  /// montre les messages précis de chaque champ, pas le message général ;
  /// celui du nom du client s'affiche déjà sous son champ.
  static String? _describe(ApiException error) {
    final messages = <String>{
      for (final entry in error.fieldErrors.entries)
        if (entry.key != 'nom_client') ...entry.value,
    };
    if (messages.isNotEmpty) {
      return messages.join('\n');
    }
    return error.fieldErrors.isEmpty ? error.message : null;
  }

  Future<bool> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quitter sans envoyer ?'),
        content: const Text('Les changements du panier seront perdus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Rester'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Quitter'),
          ),
        ],
      ),
    );
    return leave ?? false;
  }
}

/// Minuscules et sans accents : « Pâtes » se trouve en tapant « pates ».
String normalizeForSearch(String text) {
  const accents = {
    'à': 'a',
    'â': 'a',
    'ä': 'a',
    'á': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'î': 'i',
    'ï': 'i',
    'í': 'i',
    'ô': 'o',
    'ö': 'o',
    'ó': 'o',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ú': 'u',
    'ç': 'c',
    'œ': 'oe',
    'æ': 'ae',
    'ÿ': 'y',
  };
  final buffer = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    buffer.write(accents[char] ?? char);
  }
  return buffer.toString();
}

/// Une ligne du menu, avec le bouton d'ajout ou les boutons + et −.
class _MenuItemTile extends StatelessWidget {
  const _MenuItemTile({
    required this.item,
    required this.quantity,
    required this.onAdd,
    required this.onRemove,
  });

  final MenuItem item;
  final int quantity;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final price = formatMoney(item.prix);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      enabled: item.disponible,
      // Toucher la miniature ouvre la photo ; le reste de la ligne ajoute
      // le plat au panier.
      leading: DishThumbnail(item: item, dimmed: !item.disponible),
      title: Text(item.nom),
      subtitle: Text(item.disponible ? price : '$price · Épuisé'),
      onTap: item.disponible ? onAdd : null,
      trailing: item.disponible
          ? _MenuItemAction(
              item: item,
              quantity: quantity,
              onAdd: onAdd,
              onRemove: onRemove,
            )
          : null,
    );
  }
}

/// Le bouton d'un plat du menu : « Ajouter », puis les boutons − et +
/// une fois le plat dans le panier. Rien pour un plat épuisé.
class _MenuItemAction extends StatelessWidget {
  const _MenuItemAction({
    required this.item,
    required this.quantity,
    required this.onAdd,
    required this.onRemove,
  });

  final MenuItem item;
  final int quantity;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    if (!item.disponible) {
      return const SizedBox.shrink();
    }
    if (quantity == 0) {
      return IconButton.filledTonal(
        tooltip: 'Ajouter ${item.nom}',
        icon: const Icon(Icons.add),
        onPressed: onAdd,
      );
    }
    return QuantityStepper(
      label: item.nom,
      quantity: quantity,
      onIncrement: quantity < OrderDraft.maxQuantity ? onAdd : null,
      onDecrement: onRemove,
    );
  }
}

/// Une ligne du panier : nom, sous-total, note, et les boutons + et −.
class _CartLineTile extends StatelessWidget {
  const _CartLineTile({
    required this.line,
    required this.onIncrement,
    required this.onDecrement,
    required this.onEditNote,
  });

  final DraftLine line;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onEditNote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.nom, style: theme.textTheme.titleMedium),
                Text(
                  formatMoney(line.sousTotal),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (line.note.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(line.note, style: theme.textTheme.bodyMedium),
                  ),
                TextButton.icon(
                  onPressed: onEditNote,
                  icon: const Icon(Icons.edit_note),
                  label: Text(
                    line.note.isEmpty ? 'Ajouter une note' : 'Modifier la note',
                  ),
                ),
              ],
            ),
          ),
          QuantityStepper(
            label: line.nom,
            quantity: line.quantite,
            onIncrement: line.quantite < OrderDraft.maxQuantity
                ? onIncrement
                : null,
            onDecrement: onDecrement,
          ),
        ],
      ),
    );
  }
}

/// Les boutons − et + autour d'une quantité.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.label,
    required this.quantity,
    required this.onIncrement,
    required this.onDecrement,
  });

  /// Nom du plat, lu par le lecteur d'écran sur chaque bouton.
  final String label;
  final int quantity;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Retirer $label',
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: onDecrement,
        ),
        SizedBox(
          width: 28,
          child: Text(
            '$quantity',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          tooltip: 'Ajouter $label',
          icon: const Icon(Icons.add_circle_outline),
          onPressed: onIncrement,
        ),
      ],
    );
  }
}
