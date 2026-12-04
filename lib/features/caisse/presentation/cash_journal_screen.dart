import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/widgets/account_button.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/caisse/data/caisse_repository.dart';
import 'package:furaha_restaurant/features/caisse/domain/payment.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Les périodes proposées dans le journal de caisse.
enum JournalPeriod {
  today('Aujourd’hui'),
  yesterday('Hier'),
  week('7 derniers jours');

  const JournalPeriod(this.label);

  final String label;

  /// La période en dates de l'API, par rapport à [now].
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
/// de paiement, et le rapport de caisse en PDF.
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
    final range = _period.rangeAt(ref.watch(clockProvider)().toLocal());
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
          onRefresh: () =>
              runWithMessage(context, () => ref.refresh(provider.future)),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _SummaryCard(summary: summary),
              const SizedBox(height: 24),
              if (user != null)
                OutlinedButton.icon(
                  onPressed: () =>
                      context.push(AppRoutes.cashReport(user.role, range)),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Rapport de caisse (PDF)'),
                ),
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
