import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/app/shells/serveur_shell.dart';
import 'package:furaha_restaurant/app/widgets/account_button.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:furaha_restaurant/core/format/api_date.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/features/admin/data/stats_repository.dart';
import 'package:furaha_restaurant/features/admin/domain/stats.dart';
import 'package:furaha_restaurant/features/admin/presentation/widgets/dashboard_widgets.dart';
import 'package:furaha_restaurant/features/appels/data/service_calls_repository.dart';
import 'package:furaha_restaurant/features/reservations/data/reservations_repository.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Les périodes proposées dans le tableau de bord.
enum StatsPeriod {
  today('Aujourd’hui', 1, 'hier'),
  week('7 jours', 7, 'les 7 jours précédents'),
  month('30 jours', 30, 'les 30 jours précédents');

  const StatsPeriod(this.label, this.days, this.previous);

  final String label;

  /// Nombre de jours, aujourd'hui compris.
  final int days;

  /// La période à laquelle l'API compare (même durée, juste avant).
  final String previous;

  /// La période en dates de l'API, par rapport à [now] : l'heure du
  /// restaurant ([restaurantWallTime]), dont seuls l'année, le mois et le
  /// jour comptent.
  DateRangeKey rangeAt(DateTime now) => (
    // DateTime(année, mois, jour - n) gère les changements de mois.
    apiDate(DateTime(now.year, now.month, now.day - (days - 1))),
    apiDate(DateTime(now.year, now.month, now.day)),
  );
}

/// Le tableau de bord de l'administration : chiffres clés, ventes par jour,
/// plats les plus vendus, et les raccourcis du quotidien (appels,
/// réservations, rapport).
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  var _period = StatsPeriod.today;

  @override
  Widget build(BuildContext context) {
    // Le jour qu'il est au restaurant (son fuseau horaire).
    final wallNow = restaurantWallTime(ref.watch(clockProvider)());
    final provider = dashboardProvider(_period.rangeAt(wallNow));
    final dashboard = ref.watch(provider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tableau de bord'),
        actions: const [AccountButton()],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                for (final period in StatsPeriod.values)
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
        value: dashboard,
        onRetry: () => ref.invalidate(provider),
        data: (dashboard) => RefreshIndicator(
          onRefresh: () =>
              runWithMessage(context, () => ref.refresh(provider.future)),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _Shortcuts(today: apiDate(wallNow)),
              const SizedBox(height: 16),
              _Revenue(summary: dashboard.summary, period: _period),
              const SizedBox(height: 12),
              _KeyFigures(summary: dashboard.summary, period: _period),
              // Un graphique d'une seule colonne n'apprendrait rien.
              if (_period != StatsPeriod.today) ...[
                const SizedBox(height: 24),
                _SalesByDay(days: dashboard.days),
              ],
              const SizedBox(height: 24),
              Text(
                'Plats les plus vendus',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              TopItemsList(items: dashboard.topItems),
            ],
          ),
        ),
      ),
    );
  }
}

/// Les raccourcis : appels en attente, réservations à confirmer et rapport
/// du jour.
class _Shortcuts extends ConsumerWidget {
  const _Shortcuts({required this.today});

  /// La date du jour (AAAA-MM-JJ), pour le rapport.
  final String today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calls = ref.watch(pendingCallsCountProvider).value ?? 0;
    final reservations = ref.watch(pendingReservationsCountProvider).value ?? 0;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            leading: CountBadge(
              count: calls,
              icon: Icons.notifications_outlined,
            ),
            title: const Text('Appels des tables'),
            subtitle: Text(
              calls == 0
                  ? 'Aucun appel en attente'
                  : calls == 1
                  ? '1 appel en attente'
                  : '$calls appels en attente',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.calls(UserRole.admin)),
          ),
          const Divider(height: 1),
          ListTile(
            leading: CountBadge(
              count: reservations,
              icon: Icons.event_note_outlined,
            ),
            title: const Text('Réservations'),
            subtitle: Text(
              reservations == 0
                  ? 'Aucune demande à confirmer'
                  : reservations == 1
                  ? '1 demande à confirmer'
                  : '$reservations demandes à confirmer',
            ),
            trailing: const Icon(Icons.chevron_right),
            // Un onglet de l'administration : on y passe, sans empiler.
            onTap: () => context.go(
              AppRoutes.reservations(UserRole.admin, pending: true),
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined),
            title: const Text('Rapport du jour (PDF)'),
            subtitle: const Text('Ventes, paiements et commandes du jour'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                context.push(AppRoutes.dailyReport(UserRole.admin, today)),
          ),
        ],
      ),
    );
  }
}

/// Le chiffre d'affaires, en grand, avec son évolution.
class _Revenue extends StatelessWidget {
  const _Revenue({required this.summary, required this.period});

  final StatsSummary summary;
  final StatsPeriod period;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const KickerLabel('Chiffre d’affaires'),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                formatMoney(summary.chiffreAffaires),
                style: theme.textTheme.displayMedium,
              ),
            ),
            const SizedBox(height: 4),
            DeltaLabel(
              variation: summary.variationChiffreAffaires,
              comparedTo: period.previous,
            ),
          ],
        ),
      ),
    );
  }
}

/// Les autres chiffres clés : deux tuiles par ligne sur téléphone, quatre
/// sur un écran large.
class _KeyFigures extends StatelessWidget {
  const _KeyFigures({required this.summary, required this.period});

  final StatsSummary summary;
  final StatsPeriod period;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      StatTile(
        label: 'Commandes',
        value: '${summary.nombreCommandes}',
        delta: DeltaLabel(
          variation: summary.variationNombreCommandes,
          comparedTo: period.previous,
        ),
        caption:
            'Sur place ${summary.commandesSurPlace} · '
            'À emporter ${summary.commandesEmporter}',
      ),
      StatTile(
        label: 'Panier moyen',
        value: formatMoney(summary.panierMoyen),
        caption: 'Par commande payée',
      ),
      StatTile(
        label: 'Annulations',
        value: formatPercent(summary.tauxAnnulation),
        caption: 'Des commandes de la période',
      ),
      StatTile(
        label: 'Tables occupées',
        value: '${summary.tablesOccupees}$nbsp/$nbsp${summary.nombreTables}',
        caption: 'En ce moment',
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final perRow = constraints.maxWidth >= 600 ? 4 : 2;
        return Column(
          children: [
            for (var start = 0; start < tiles.length; start += perRow) ...[
              if (start > 0) const SizedBox(height: 12),
              // Les tuiles d'une même ligne ont la même hauteur.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = start; i < start + perRow; i++) ...[
                      if (i > start) const SizedBox(width: 12),
                      Expanded(child: tiles[i]),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Le graphique des ventes par jour, et le même contenu en tableau.
class _SalesByDay extends StatelessWidget {
  const _SalesByDay({required this.days});

  final List<DailySales> days;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final best = days.isEmpty
        ? null
        : days.reduce((a, b) => b.chiffreAffaires > a.chiffreAffaires ? b : a);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Ventes par jour', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            if (best == null || best.chiffreAffaires <= 0) ...[
              Text('Aucune vente sur la période.', style: secondary),
              const SizedBox(height: 12),
            ] else ...[
              Text(
                'Meilleur jour$nbsp: ${formatDay(best.date)} · '
                '${formatMoney(best.chiffreAffaires)}',
                style: secondary,
              ),
              const SizedBox(height: 16),
              DailySalesChart(days: days),
              const SizedBox(height: 8),
              // Le détail chiffré, pour qui préfère un tableau au graphique.
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Détail par jour'),
                children: [
                  for (final day in days.reversed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(formatDay(day.date)),
                      subtitle: Text(ordersCount(day.nombreCommandes)),
                      trailing: Text(
                        formatMoney(day.chiffreAffaires),
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
