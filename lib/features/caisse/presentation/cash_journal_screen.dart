import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/widgets/account_button.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/features/affichage/application/display_preferences_controller.dart';
import 'package:furaha_restaurant/features/affichage/presentation/display_mode_button.dart';
import 'package:furaha_restaurant/features/affichage/presentation/layouts.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/caisse/data/caisse_repository.dart';
import 'package:furaha_restaurant/features/caisse/domain/payment.dart';
import 'package:furaha_restaurant/features/caisse/presentation/widgets/payments_view.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Les périodes proposées dans le journal de caisse.
enum JournalPeriod {
  today('Aujourd’hui'),
  yesterday('Hier'),
  week('7 derniers jours');

  const JournalPeriod(this.label);

  final String label;

  /// La période en dates de l'API, par rapport à [now] : l'heure du
  /// restaurant ([restaurantWallTime]), dont seuls l'année, le mois et le
  /// jour comptent.
  DateRangeKey rangeAt(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return switch (this) {
      JournalPeriod.today => (apiDate(today), apiDate(today)),
      JournalPeriod.yesterday => (
        apiDate(today.subtract(const Duration(days: 1))),
        apiDate(today.subtract(const Duration(days: 1))),
      ),
      JournalPeriod.week => (
        apiDate(today.subtract(const Duration(days: 6))),
        apiDate(today),
      ),
    };
  }
}

/// Le journal de caisse : total encaissé sur une période, détail par mode
/// de paiement, le rapport de caisse en PDF et la liste des paiements
/// (en liste, cartes ou tableau, au choix de chacun).
class CashJournalScreen extends ConsumerStatefulWidget {
  const CashJournalScreen({super.key});

  @override
  ConsumerState<CashJournalScreen> createState() => _CashJournalScreenState();
}

class _CashJournalScreenState extends ConsumerState<CashJournalScreen> {
  var _period = JournalPeriod.today;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    // Le jour qu'il est au restaurant (son fuseau horaire).
    final range = _period.rangeAt(
      restaurantWallTime(ref.watch(clockProvider)()),
    );
    final provider = paymentsSummaryProvider(range);
    final summary = ref.watch(provider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Journal de caisse'),
        actions: const [AccountButton()],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                for (final period in JournalPeriod.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(period.label),
                      selected: period == _period,
                      onSelected: (_) => setState(() => _period = period),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      body: AsyncValueView(
        value: summary,
        onRetry: () => ref.invalidate(provider),
        data: (summary) => RefreshIndicator(
          onRefresh: () => runWithMessage(context, () {
            ref.invalidate(paymentsListProvider(range));
            return ref.refresh(provider.future);
          }),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _SummaryCard(summary: summary),
              const SizedBox(height: 16),
              if (user != null)
                OutlinedButton.icon(
                  onPressed: () =>
                      context.push(AppRoutes.cashReport(user.role, range)),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Rapport de caisse (PDF)'),
                ),
              const SizedBox(height: 24),
              _PeriodPayments(range: range),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});

  final PaymentsSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    String count(int n) => n > 1 ? '$n paiements' : '$n paiement';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const KickerLabel('Total encaissé'),
            const SizedBox(height: 4),
            Text(
              formatMoney(summary.total),
              style: theme.textTheme.displaySmall,
            ),
            Text(count(summary.count), style: secondary),
            const Divider(height: 32),
            for (final mode in PaymentMode.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(mode.label, style: theme.textTheme.titleMedium),
                          Text(
                            count(summary.byMode[mode]?.$2 ?? 0),
                            style: secondary,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatMoney(summary.byMode[mode]?.$1 ?? 0),
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Les paiements de la période, du plus récent au plus ancien. Toucher un
/// paiement ouvre sa commande.
class _PeriodPayments extends ConsumerWidget {
  const _PeriodPayments({required this.range});

  final DateRangeKey range;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final user = ref.watch(currentUserProvider);
    final provider = paymentsListProvider(range);
    final payments = ref.watch(provider);
    final mode = ref.watch(displayModeProvider(DisplayModule.payments));
    final now = ref.watch(clockProvider)();
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          title: KickerLabel('Paiements de la période'),
          trailing: DisplayModeButton(module: DisplayModule.payments),
        ),
        const SizedBox(height: 4),
        switch (payments) {
          AsyncValue(:final value?) when value.items.isEmpty => Text(
            'Aucun paiement sur cette période.',
            style: secondary,
          ),
          AsyncValue(:final value?) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PaymentsView(
                payments: value.items,
                mode: mode,
                now: now,
                onOpenOrder: user == null
                    ? null
                    : (orderId) =>
                          context.push(AppRoutes.order(user.role, orderId)),
              ),
              if (value.hasMore)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Les ${value.items.length} paiements les plus récents, '
                    'sur ${value.total}. Le rapport PDF les contient tous.',
                    style: secondary,
                  ),
                ),
            ],
          ),
          AsyncValue(:final error?) => MessageView(
            icon: Icons.cloud_off_outlined,
            message: errorMessageOf(error),
            actionLabel: 'Réessayer',
            onAction: () => ref.invalidate(provider),
          ),
          _ => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
        },
      ],
    );
  }
}
