import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:furaha_restaurant/app/widgets/status_pill.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/presentation/display_mode_button.dart';
import 'package:furaha_restaurant/features/affichage/presentation/layouts.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/caisse/presentation/widgets/payments_view.dart';
import 'package:furaha_restaurant/features/commandes/application/orders_controllers.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';
import 'package:furaha_restaurant/features/commandes/presentation/widgets/order_history_view.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Le détail d'une commande : plats, total, étapes, et les actions que le
/// rôle connecté peut faire (valider, servir, annuler…).
class OrderDetailScreen extends ConsumerStatefulWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final int orderId;

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  /// Vrai pendant l'envoi d'une action : les boutons sont désactivés.
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final provider = orderDetailProvider(widget.orderId);
    final order = ref.watch(provider);
    final user = ref.watch(currentUserProvider);
    final now = ref.watch(clockProvider)();

    return Scaffold(
      appBar: AppBar(title: Text('Commande n°$nbsp${widget.orderId}')),
      body: AsyncValueView(
        value: order,
        onRetry: () => ref.invalidate(provider),
        data: (order) => RefreshIndicator(
          onRefresh: () =>
              runWithMessage(context, () => ref.refresh(provider.future)),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _Header(order: order, now: now),
              const SizedBox(height: 16),
              _Items(order: order),
              const SizedBox(height: 16),
              _Timeline(order: order, now: now),
              if (order.payments.isNotEmpty) ...[
                const SizedBox(height: 16),
                _Payments(order: order, now: now),
              ],
              if (user != null) ..._actions(order, user.role),
            ],
          ),
        ),
      ),
    );
  }

  /// Les boutons d'action, selon le statut et le rôle.
  List<Widget> _actions(Order order, UserRole role) {
    final next = order.statut.nextFor(role);
    final canEdit =
        order.canEditItems &&
        (role == UserRole.serveur || role == UserRole.admin);
    final scheme = Theme.of(context).colorScheme;
    final canCollect =
        order.statut == OrderStatus.servie &&
        (role == UserRole.caissier || role == UserRole.admin);
    final hasDocuments = order.hasDocumentsFor(role);
    final buttons = <Widget>[
      if (canCollect)
        FilledButton.icon(
          onPressed: () => context.push(AppRoutes.payOrder(role, order.id)),
          icon: const Icon(Icons.point_of_sale),
          label: const Text('Encaisser'),
        ),
      // Commande payée : le ticket de caisse (petit format, pour le
      // client au comptoir) et la facture (A4, numérotée), à imprimer ou
      // à partager depuis le visualiseur.
      if (hasDocuments) ...[
        OutlinedButton.icon(
          onPressed: () => context.push(AppRoutes.receipt(role, order.id)),
          icon: const Icon(Icons.receipt_long_outlined),
          label: const Text('Ticket de caisse'),
        ),
        OutlinedButton.icon(
          onPressed: () => context.push(AppRoutes.invoice(role, order.id)),
          icon: const Icon(Icons.description_outlined),
          label: const Text('Facture'),
        ),
      ],
      for (final status in next)
        if (status != OrderStatus.annulee)
          FilledButton(
            onPressed: _busy ? null : () => _changeStatus(order, status),
            child: Text(order.statut.actionLabel(status)),
          ),
      if (canEdit)
        OutlinedButton.icon(
          onPressed: _busy
              ? null
              : () => context.push(AppRoutes.editOrder(role, order.id)),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Modifier les articles'),
        ),
      if (next.contains(OrderStatus.annulee))
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: scheme.error,
            side: BorderSide(color: scheme.error),
          ),
          onPressed: _busy
              ? null
              : () => _changeStatus(order, OrderStatus.annulee),
          child: Text(order.statut.actionLabel(OrderStatus.annulee)),
        ),
    ];
    return [
      for (final button in buttons) ...[const SizedBox(height: 12), button],
    ];
  }

  Future<void> _changeStatus(Order order, OrderStatus next) async {
    if (next == OrderStatus.annulee && !await _confirmCancel(order)) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() => _busy = true);
    final provider = orderDetailProvider(widget.orderId);
    try {
      await ref.read(provider.notifier).changeStatus(next);
      if (mounted) {
        showMessage(context, _successMessage(order.statut, next));
      }
    } on ApiException catch (error) {
      if (mounted) {
        showMessage(context, error.message);
        // La commande a pu changer entre-temps (autre appareil) : on la
        // recharge pour afficher son vrai statut.
        ref.invalidate(provider);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<bool> _confirmCancel(Order order) async {
    final refuse = order.statut == OrderStatus.aValider;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          refuse ? 'Refuser cette commande ?' : 'Annuler cette commande ?',
        ),
        content: Text(
          refuse
              ? 'La commande passée par QR code ne sera pas préparée.'
              : 'La commande sera retirée de la file de la cuisine. Cette '
                    'action est définitive.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Garder la commande'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(refuse ? 'Refuser' : 'Annuler la commande'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  static String _successMessage(OrderStatus from, OrderStatus to) =>
      switch ((from, to)) {
        (OrderStatus.aValider, OrderStatus.enAttente) =>
          'Commande validée : elle part en cuisine.',
        (OrderStatus.aValider, OrderStatus.annulee) => 'Commande refusée.',
        (_, OrderStatus.annulee) => 'Commande annulée.',
        (_, OrderStatus.enPreparation) => 'Préparation commencée.',
        (_, OrderStatus.prete) => 'Commande prête.',
        (_, OrderStatus.servie) => 'Commande servie.',
        _ => 'Statut mis à jour : ${to.label}.',
      };
}

/// En-tête : table ou client, statut, qui a pris la commande.
class _Header extends StatelessWidget {
  const _Header({required this.order, required this.now});

  final Order order;
  final DateTime now;

  /// « Table 4 » sur place ; le nom du client à emporter.
  static String _headline(Order order) {
    if (order.tableNumero case final numero?) {
      return 'Table $numero';
    }
    final client = order.nomClient;
    return client == null || client.isEmpty ? order.type.label : client;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final serveur = order.serveurNom;
    final client = order.nomClient;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KickerLabel(order.type.label),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _headline(order),
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                const SizedBox(width: 8),
                OrderStatusPill(order.statut),
              ],
            ),
            const SizedBox(height: 8),
            // Sur place, le nom du client (commande par QR code) s'affiche ici ;
            // à emporter, il sert déjà de titre.
            if (client != null &&
                client.isNotEmpty &&
                order.tableNumero != null)
              Text('Client$nbsp: $client', style: secondary),
            if (serveur != null)
              Text('Prise par $serveur', style: secondary)
            else if (order.fromQrCode)
              Text('Passée par le client, par QR code', style: secondary),
          ],
        ),
      ),
    );
  }
}

/// Les plats commandés et le total.
class _Items extends StatelessWidget {
  const _Items({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const KickerLabel('Articles'),
            const SizedBox(height: 8),
            for (final line in order.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 40,
                      child: Text(
                        '${line.quantite}$nbsp×',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            line.displayName,
                            style: theme.textTheme.bodyLarge,
                          ),
                          if (line.note case final note? when note.isNotEmpty)
                            Text(note, style: secondary),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatMoney(line.sousTotal),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            const Divider(height: 24),
            _AmountRow(
              label: 'Total',
              amount: order.total,
              style: theme.textTheme.titleMedium,
            ),
            if (order.montantPaye > 0) ...[
              const SizedBox(height: 4),
              _AmountRow(
                label: 'Déjà payé',
                amount: order.montantPaye,
                style: secondary,
              ),
              _AmountRow(
                label: 'Reste à payer',
                amount: order.resteAPayer,
                style: secondary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({required this.label, required this.amount, this.style});

  final String label;
  final double amount;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, style: style)),
        Text(formatMoney(amount), style: style),
      ],
    );
  }
}

/// Les étapes déjà franchies, avec leur heure : en chronologie (d'origine)
/// ou en tableau, au choix de chacun (bouton à droite du titre).
class _Timeline extends ConsumerWidget {
  const _Timeline({required this.order, required this.now});

  final Order order;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final steps = historyOf(order);
    if (steps.isEmpty) {
      return const SizedBox.shrink();
    }
    final mode = ref.watch(displayModeProvider(DisplayModule.history));
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(
              title: KickerLabel('Suivi'),
              trailing: DisplayModeButton(module: DisplayModule.history),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: OrderHistoryView(steps: steps, mode: mode, now: now),
            ),
          ],
        ),
      ),
    );
  }
}

/// Les paiements déjà enregistrés sur la commande : en liste (d'origine),
/// en cartes ou en tableau.
class _Payments extends ConsumerWidget {
  const _Payments({required this.order, required this.now});

  final Order order;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(displayModeProvider(DisplayModule.payments));
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(
              title: KickerLabel('Paiements'),
              trailing: DisplayModeButton(module: DisplayModule.payments),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: PaymentsView(
                payments: order.payments,
                mode: mode,
                now: now,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
