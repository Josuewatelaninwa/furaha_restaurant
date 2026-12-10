import 'dart:math' as math;

import 'package:furaha_restaurant/app/theme/status_palette.dart';
import 'package:furaha_restaurant/app/widgets/status_pill.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/features/tables/domain/restaurant_table.dart';
import 'package:material_ui/material_ui.dart';

/// Le plan de salle : chaque table dessinée avec ses chaises, sa taille
/// suivant son nombre de places.
///
/// L'API ne donne pas la position des tables dans la salle (DEMANDE AU
/// BACKEND n° 5) : le plan les range par numéro, et le dit.
class TablePlan extends StatelessWidget {
  const TablePlan({super.key, required this.tables, this.onTap});

  final List<RestaurantTable> tables;
  final ValueChanged<RestaurantTable>? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sorted = [...tables]..sort((a, b) => a.numero.compareTo(b.numero));
    final onTap = this.onTap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Plan automatique$nbsp: les tables sont rangées par numéro.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        DecoratedBox(
          // Le « sol » de la salle.
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final table in sorted)
                  _PlanTable(
                    table: table,
                    onTap: onTap == null ? null : () => onTap(table),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Une table du plan : le dessin (numéro au centre), ses places et son
/// état écrits dessous. L'état n'est jamais montré par la couleur seule.
class _PlanTable extends StatelessWidget {
  const _PlanTable({required this.table, this.onTap});

  final RestaurantTable table;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = StatusPalette.table(table.statut, scheme);
    final geometry = TableGeometry.forSeats(table.capacite);
    final places = table.capacite > 1 ? '${table.capacite} places' : '1 place';
    return Semantics(
      button: onTap != null,
      label: 'Table ${table.numero}, $places, ${table.statut.label}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.fromSize(
                size: geometry.size,
                child: CustomPaint(
                  painter: _TablePainter(
                    seats: table.capacite,
                    fill: colors.background,
                    outline: scheme.outline,
                  ),
                  child: Center(
                    child: SizedBox(
                      width: geometry.table.width - 8,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${table.numero}',
                          // Grand chiffre : Fraunces semi-gras, par le thème.
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: colors.foreground,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                places,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              TableStatusPill(table.statut),
            ],
          ),
        ),
      ),
    );
  }
}

/// La forme d'une table dessinée sur le plan et la place de ses chaises,
/// selon son nombre de places :
/// - 1 ou 2 places : table ronde, une chaise de chaque côté ;
/// - 3 ou 4 places : table carrée, une chaise par côté ;
/// - au-delà : table rectangulaire, les chaises en face à face.
class TableGeometry {
  const TableGeometry._(
    this.size,
    this.table,
    this.chairs, {
    required this.round,
  });

  factory TableGeometry.forSeats(int seats) {
    final drawn = seats.clamp(1, maxChairs);
    if (drawn <= 2) {
      const diameter = 56.0;
      const size = Size.square(diameter + 2 * _margin);
      final middle = size.height / 2 - _chairLength / 2;
      return TableGeometry._(
        size,
        const Rect.fromLTWH(_margin, _margin, diameter, diameter),
        [
          Rect.fromLTWH(0, middle, _chairDepth, _chairLength),
          if (drawn == 2)
            Rect.fromLTWH(
              size.width - _chairDepth,
              middle,
              _chairDepth,
              _chairLength,
            ),
        ],
        round: true,
      );
    }
    if (drawn <= 4) {
      const side = 64.0;
      const size = Size.square(side + 2 * _margin);
      final middle = size.width / 2 - _chairLength / 2;
      final sides = [
        Rect.fromLTWH(middle, 0, _chairLength, _chairDepth),
        Rect.fromLTWH(
          size.width - _chairDepth,
          middle,
          _chairDepth,
          _chairLength,
        ),
        Rect.fromLTWH(
          middle,
          size.height - _chairDepth,
          _chairLength,
          _chairDepth,
        ),
        Rect.fromLTWH(0, middle, _chairDepth, _chairLength),
      ];
      return TableGeometry._(
        size,
        const Rect.fromLTWH(_margin, _margin, side, side),
        sides.take(drawn).toList(),
        round: false,
      );
    }
    final top = (drawn / 2).ceil();
    final bottom = drawn - top;
    // Une chaise et l'espace qui la suit.
    const pitch = _chairLength + 8;
    final width = math.max(64.0, top * pitch + 8);
    const height = 64.0;
    final size = Size(width + 2 * _margin, height + 2 * _margin);
    List<Rect> row(int count, double y) {
      final step = width / count;
      return [
        for (var i = 0; i < count; i++)
          Rect.fromLTWH(
            _margin + step * (i + 0.5) - _chairLength / 2,
            y,
            _chairLength,
            _chairDepth,
          ),
      ];
    }

    return TableGeometry._(
      size,
      Rect.fromLTWH(_margin, _margin, width, height),
      [...row(top, 0), ...row(bottom, size.height - _chairDepth)],
      round: false,
    );
  }

  /// Au-delà, toutes les chaises ne sont pas dessinées (le nombre exact
  /// de places est écrit sous la table).
  static const maxChairs = 12;

  static const _chairLength = 18.0;
  static const _chairDepth = 10.0;

  /// La bande autour de la table où se placent les chaises.
  static const _margin = _chairDepth + 4;

  /// La taille du dessin entier, chaises comprises.
  final Size size;

  /// Le plateau de la table.
  final Rect table;
  final List<Rect> chairs;
  final bool round;
}

class _TablePainter extends CustomPainter {
  const _TablePainter({
    required this.seats,
    required this.fill,
    required this.outline,
  });

  final int seats;
  final Color fill;

  /// Bord de la table et chaises : au moins 3:1 sur le sol, en clair
  /// comme en sombre.
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = TableGeometry.forSeats(seats);
    final chairPaint = Paint()..color = outline;
    for (final chair in geometry.chairs) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(chair, const Radius.circular(3)),
        chairPaint,
      );
    }
    final fillPaint = Paint()..color = fill;
    final edgePaint = Paint()
      ..color = outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    if (geometry.round) {
      canvas
        ..drawOval(geometry.table, fillPaint)
        ..drawOval(geometry.table, edgePaint);
    } else {
      final plate = RRect.fromRectAndRadius(
        geometry.table,
        const Radius.circular(10),
      );
      canvas
        ..drawRRect(plate, fillPaint)
        ..drawRRect(plate, edgePaint);
    }
  }

  @override
  bool shouldRepaint(_TablePainter oldDelegate) =>
      oldDelegate.seats != seats ||
      oldDelegate.fill != fill ||
      oldDelegate.outline != outline;
}
