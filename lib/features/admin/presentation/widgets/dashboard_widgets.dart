import 'dart:math' as math;

import 'package:furaha_restaurant/app/theme/chart_colors.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/features/admin/domain/stats.dart';
import 'package:material_ui/material_ui.dart';

/// « 1 commande », « 12 commandes ».
String ordersCount(int count) =>
    count > 1 ? '$count commandes' : '$count commande';

/// Une tuile de chiffre clé : libellé, valeur, puis en option une
/// variation ([delta]) et une précision ([caption]).
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.delta,
    this.caption,
  });

  final String label;
  final String value;
  final Widget? delta;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.colorScheme.onSurfaceVariant;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(color: secondary),
            ),
            const SizedBox(height: 4),
            // Une valeur trop longue rétrécit au lieu de déborder.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: theme.textTheme.headlineSmall),
            ),
            if (delta case final delta?) ...[const SizedBox(height: 4), delta],
            if (caption case final caption?) ...[
              const SizedBox(height: 4),
              Text(
                caption,
                style: theme.textTheme.bodySmall?.copyWith(color: secondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Une variation par rapport à la période précédente : flèche, signe et
/// texte (« +12,5 % par rapport à hier »). Le sens se lit sans la couleur.
class DeltaLabel extends StatelessWidget {
  const DeltaLabel({
    super.key,
    required this.variation,
    required this.comparedTo,
    this.upIsGood = true,
  });

  /// En pourcentage ; `null` quand la comparaison est impossible.
  final double? variation;

  /// La période de comparaison : « hier », « les 7 jours précédents ».
  final String comparedTo;

  /// Vrai quand une hausse est une bonne nouvelle (ventes, commandes).
  final bool upIsGood;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final style = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final variation = this.variation;
    if (variation == null) {
      return Text('Pas de comparaison possible avec $comparedTo', style: style);
    }
    final tenths = (variation * 10).round();
    final (icon, color, text) = switch (tenths) {
      0 => (
        Icons.trending_flat,
        scheme.onSurfaceVariant,
        'Stable par rapport à $comparedTo',
      ),
      > 0 => (
        Icons.arrow_upward,
        upIsGood ? ChartColors.good(scheme) : ChartColors.bad(scheme),
        '${formatPercent(variation, signed: true)} par rapport à $comparedTo',
      ),
      _ => (
        Icons.arrow_downward,
        upIsGood ? ChartColors.bad(scheme) : ChartColors.good(scheme),
        '${formatPercent(variation, signed: true)} par rapport à $comparedTo',
      ),
    };
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Expanded(child: Text(text, style: style)),
      ],
    );
  }
}

/// Arrondit vers le haut à un nombre « rond » (1, 2, 2,5 ou 5 × 10ⁿ, au
/// moins 10) : le haut de l'axe, pour des graduations lisibles.
double niceCeiling(double value) {
  if (value <= 10) {
    return 10;
  }
  final power = math.pow(10, (math.log(value) / math.ln10).floor()).toDouble();
  final fraction = value / power;
  final nice = fraction <= 1
      ? 1.0
      : fraction <= 2
      ? 2.0
      : fraction <= 2.5
      ? 2.5
      : fraction <= 5
      ? 5.0
      : 10.0;
  return nice * power;
}

/// Les ventes par jour en colonnes : une colonne par jour, sa hauteur
/// proportionnelle au chiffre d'affaires. Un appui sur une colonne (ou le
/// survol à la souris) affiche le détail du jour.
class DailySalesChart extends StatelessWidget {
  const DailySalesChart({super.key, required this.days});

  final List<DailySales> days;

  static const _plotHeight = 160.0;

  /// Largeur réservée aux graduations, à gauche.
  static const _axisWidth = 64.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final axisStyle = theme.textTheme.labelSmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final maxValue = days.fold<double>(
      0,
      (max, day) => math.max(max, day.chiffreAffaires),
    );
    final top = niceCeiling(maxValue);
    // Sur 7 jours, chaque jour est nommé ; au-delà, un jour sur cinq.
    final labelEvery = days.length <= 7 ? 1 : 5;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: _plotHeight,
          child: CustomPaint(
            painter: _AxisPainter(
              top: top,
              gridColor: ChartColors.grid(scheme),
              labelStyle: axisStyle,
              axisWidth: _axisWidth,
              textDirection: Directionality.of(context),
            ),
            child: Padding(
              padding: const EdgeInsets.only(left: _axisWidth),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final day in days)
                    Expanded(
                      child: _DayColumn(
                        day: day,
                        fraction: day.chiffreAffaires / top,
                        color: ChartColors.bar(scheme),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: _axisWidth),
          child: Row(
            children: [
              for (final (index, day) in days.indexed)
                Expanded(
                  child: Text(
                    index % labelEvery == 0 ? '${day.date.day}' : '',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: axisStyle,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Une colonne du graphique : la zone d'appui couvre toute la hauteur
/// (plus facile à toucher que la barre seule).
class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.day,
    required this.fraction,
    required this.color,
  });

  final DailySales day;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final detail =
        '${formatDay(day.date)}$nbsp: ${formatMoney(day.chiffreAffaires)} · '
        '${ordersCount(day.nombreCommandes)}';
    return Tooltip(
      message: detail,
      triggerMode: TooltipTriggerMode.tap,
      child: Semantics(
        label: detail,
        excludeSemantics: true,
        child: ColoredBox(
          color: Colors.transparent,
          child: LayoutBuilder(
            builder: (context, constraints) => Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                // 24 pixels au plus, et 2 pixels d'air entre deux barres.
                width: math.max(2, math.min(24, constraints.maxWidth - 2)),
                height: fraction.clamp(0.0, 1.0) * constraints.maxHeight,
                decoration: BoxDecoration(
                  color: color,
                  // Arrondi côté valeur, droit sur la ligne de base.
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Les trois lignes de repère (0, moitié, haut) et leurs graduations.
class _AxisPainter extends CustomPainter {
  _AxisPainter({
    required this.top,
    required this.gridColor,
    required this.labelStyle,
    required this.axisWidth,
    required this.textDirection,
  });

  final double top;
  final Color gridColor;
  final TextStyle? labelStyle;
  final double axisWidth;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (final tick in [0.0, top / 2, top]) {
      // y = 0 en haut : la ligne de base est en bas du graphique.
      final y = (size.height - tick / top * size.height).clamp(
        0.5,
        size.height - 0.5,
      );
      canvas.drawLine(Offset(axisWidth, y), Offset(size.width, y), grid);
      final label = TextPainter(
        text: TextSpan(text: formatInteger(tick), style: labelStyle),
        textDirection: textDirection,
      )..layout(maxWidth: axisWidth - 8);
      final labelY = (y - label.height / 2).clamp(
        0.0,
        size.height - label.height,
      );
      label
        ..paint(canvas, Offset(axisWidth - 8 - label.width, labelY))
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_AxisPainter oldDelegate) =>
      oldDelegate.top != top ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.labelStyle != labelStyle;
}

/// Les plats les plus vendus : barres horizontales classées, toutes de la
/// même couleur, avec le nom et le nombre de portions en texte.
class TopItemsList extends StatelessWidget {
  const TopItemsList({super.key, required this.items});

  final List<TopItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    if (items.isEmpty) {
      return Text(
        'Aucun plat vendu sur la période.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      );
    }
    final maxQuantity = items.fold<int>(
      1,
      (max, item) => math.max(max, item.quantiteTotale),
    );
    String sold(int count) => count > 1 ? '$count vendus' : '$count vendu';
    return Column(
      children: [
        for (final (index, item) in items.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Semantics(
              label:
                  '${index + 1}. ${item.nom} : ${sold(item.quantiteTotale)}, '
                  '${formatMoney(item.chiffreAffaires)}',
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${index + 1}. ${item.nom}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        sold(item.quantiteTotale),
                        style: theme.textTheme.titleSmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  LayoutBuilder(
                    builder: (context, constraints) => Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: math.max(
                          4,
                          constraints.maxWidth *
                              item.quantiteTotale /
                              maxQuantity,
                        ),
                        height: 10,
                        decoration: BoxDecoration(
                          color: ChartColors.bar(scheme),
                          borderRadius: const BorderRadius.horizontal(
                            right: Radius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(formatMoney(item.chiffreAffaires), style: secondary),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
