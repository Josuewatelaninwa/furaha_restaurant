import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/caisse/data/caisse_repository.dart';
import 'package:furaha_restaurant/features/caisse/domain/payment.dart';
import 'package:furaha_restaurant/features/commandes/application/orders_controllers.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// L'encaissement d'une commande servie : mode de paiement, montant (le
/// reste à payer par défaut), et pour les espèces le montant reçu, pour
/// annoncer la monnaie à rendre. Plusieurs paiements sont possibles
/// (addition partagée) jusqu'au paiement complet.
class PaymentScreen extends ConsumerStatefulWidget {
  const PaymentScreen({super.key, required this.orderId});

  final int orderId;

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  final _amount = TextEditingController();
  final _received = TextEditingController();

  /// Le mode choisi : les espèces si le restaurant les accepte, sinon le
  /// premier mode proposé.
  var _mode = PaymentMode.offered.contains(PaymentMode.especes)
      ? PaymentMode.especes
      : PaymentMode.offered.first;
  var _sending = false;
  String? _amountError;
  String? _receivedError;
  String? _formError;

  /// Le dernier paiement enregistré (pour afficher la monnaie à rendre).
  OrderPayment? _lastPayment;

  /// Reste à payer pour lequel le champ « montant » a été prérempli.
  double? _prefilledFor;

  @override
  void dispose() {
    _amount.dispose();
    _received.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = orderDetailProvider(widget.orderId);
    final order = ref.watch(provider);
    return Scaffold(
      appBar: AppBar(title: Text('Encaisser la n°$nbsp${widget.orderId}')),
      body: AsyncValueView(
        value: order,
        onRetry: () => ref.invalidate(provider),
        data: (order) {
          // Champ prérempli avec le reste à payer (à nouveau s'il change).
          if (_prefilledFor != order.resteAPayer) {
            _prefilledFor = order.resteAPayer;
            _amount.text = amountForInput(order.resteAPayer);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _Summary(order: order),
              const SizedBox(height: 16),
              if (_lastPayment case final payment?) ...[
                _PaymentDone(payment: payment, order: order),
                const SizedBox(height: 16),
              ],
              ..._body(order),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _body(Order order) {
    final user = ref.watch(currentUserProvider);
    if (order.statut == OrderStatus.payee) {
      return [
        if (user != null && order.hasDocumentsFor(user.role)) ...[
          FilledButton.icon(
            onPressed: () =>
                context.pushReplacement(AppRoutes.receipt(user.role, order.id)),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('Ticket de caisse'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () =>
                context.pushReplacement(AppRoutes.invoice(user.role, order.id)),
            icon: const Icon(Icons.description_outlined),
            label: const Text('Facture'),
          ),
          const SizedBox(height: 12),
        ],
        OutlinedButton(
          onPressed: () => context.pop(),
          child: const Text('Terminer'),
        ),
      ];
    }
    if (order.statut != OrderStatus.servie) {
      return const [
        MessageView(
          icon: Icons.info_outline,
          message:
              'Une commande s’encaisse une fois servie. Revenez quand le '
              'serveur l’aura marquée comme servie.',
        ),
      ];
    }
    return _form(order);
  }

  List<Widget> _form(Order order) {
    final theme = Theme.of(context);
    final change = _changeInCents();
    return [
      Text('Mode de paiement', style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      SegmentedButton<PaymentMode>(
        segments: [
          for (final mode in PaymentMode.offered)
            ButtonSegment(value: mode, label: Text(mode.label)),
        ],
        selected: {_mode},
        showSelectedIcon: false,
        onSelectionChanged: (selection) => setState(() {
          _mode = selection.single;
          _receivedError = null;
        }),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _amount,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() => _amountError = null),
        decoration: InputDecoration(
          labelText: 'Montant encaissé',
          suffixText: restaurantSettings.currency.symbol,
          helperText: 'Moins que le reste à payer pour un paiement partagé.',
          errorText: _amountError,
        ),
      ),
      if (_mode == PaymentMode.especes) ...[
        const SizedBox(height: 16),
        TextField(
          controller: _received,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() => _receivedError = null),
          decoration: InputDecoration(
            labelText: 'Montant reçu du client (facultatif)',
            suffixText: restaurantSettings.currency.symbol,
            errorText: _receivedError,
          ),
        ),
        if (change != null) ...[
          const SizedBox(height: 8),
          Text(
            'Monnaie à rendre$nbsp: ${formatMoney(change / 100)}',
            style: theme.textTheme.titleMedium,
          ),
        ],
      ],
      if (_formError case final error?) ...[
        const SizedBox(height: 16),
        Text(
          error,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.error,
          ),
        ),
      ],
      const SizedBox(height: 24),
      FilledButton(
        onPressed: _sending ? null : () => _submit(order),
        child: _sending
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : const Text('Encaisser'),
      ),
    ];
  }

  /// Monnaie à rendre, si les deux montants sont lisibles et cohérents.
  int? _changeInCents() {
    final amount = parseAmountInCents(_amount.text);
    final received = parseAmountInCents(_received.text);
    if (amount == null || received == null || received < amount) {
      return null;
    }
    return received - amount;
  }

  Future<void> _submit(Order order) async {
    final amount = parseAmountInCents(_amount.text);
    final remaining = (order.resteAPayer * 100).round();
    final received =
        _mode == PaymentMode.especes && _received.text.trim().isNotEmpty
        ? parseAmountInCents(_received.text)
        : null;

    // Vérifications locales (le serveur vérifie aussi).
    String? amountError;
    String? receivedError;
    if (amount == null || amount <= 0) {
      amountError =
          'Indiquez un montant valide, par exemple ${amountExample()}.';
    } else if (amount > remaining) {
      amountError =
          'Le montant dépasse le reste à payer (${formatMoney(order.resteAPayer)}).';
    }
    if (_mode == PaymentMode.especes && _received.text.trim().isNotEmpty) {
      if (received == null) {
        receivedError = 'Indiquez un montant valide, par exemple 20.';
      } else if (amount != null && received < amount) {
        receivedError = 'Le montant reçu est inférieur au montant encaissé.';
      }
    }
    if (amountError != null || receivedError != null) {
      setState(() {
        _amountError = amountError;
        _receivedError = receivedError;
      });
      return;
    }

    setState(() {
      _sending = true;
      _formError = null;
    });
    try {
      final payment = await ref
          .read(caisseRepositoryProvider)
          .pay(
            order.id,
            mode: _mode,
            amountInCents: amount!,
            receivedInCents: received,
          );
      // On recharge la commande : payée, ou reste à payer mis à jour.
      ref
        ..invalidate(orderDetailProvider(order.id))
        ..invalidate(ordersListProvider);
      if (!mounted) {
        return;
      }
      setState(() {
        _lastPayment = payment;
        _received.clear();
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _amountError = error.fieldError('montant');
        _receivedError = error.fieldError('montant_recu');
        final modeError = error.fieldError('mode');
        // Erreur sans champ précis (409 par exemple) : le message de l'API.
        _formError =
            modeError ?? (error.fieldErrors.isEmpty ? error.message : null);
      });
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }
}

/// Récapitulatif : total, déjà payé, reste à payer.
class _Summary extends StatelessWidget {
  const _Summary({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget row(String label, double amount, {TextStyle? style}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(formatMoney(amount), style: style),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KickerLabel(order.title),
            const SizedBox(height: 8),
            for (final line in order.items)
              row(
                '${line.quantite}$nbsp× ${line.displayName}',
                line.sousTotal,
                style: theme.textTheme.bodyMedium,
              ),
            const Divider(height: 24),
            row('Total', order.total, style: theme.textTheme.titleMedium),
            if (order.montantPaye > 0)
              row(
                'Déjà payé',
                order.montantPaye,
                style: theme.textTheme.bodyMedium,
              ),
            row(
              'Reste à payer',
              order.resteAPayer,
              style: theme.textTheme.headlineSmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Confirmation du dernier paiement, avec la monnaie à rendre.
class _PaymentDone extends StatelessWidget {
  const _PaymentDone({required this.payment, required this.order});

  final OrderPayment payment;
  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final paid = order.statut == OrderStatus.payee;
    final rendu = payment.rendu;
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              paid ? 'Commande payée' : 'Paiement enregistré',
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${PaymentMode.labelOf(payment.mode)} · ${formatMoney(payment.montant)}',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            if (rendu != null && rendu > 0)
              Text(
                'Monnaie à rendre$nbsp: ${formatMoney(rendu)}',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            if (!paid)
              Text(
                'Reste à payer$nbsp: ${formatMoney(order.resteAPayer)}',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
