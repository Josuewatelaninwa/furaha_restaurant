import 'package:furaha_restaurant/app/theme/status_palette.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';
import 'package:furaha_restaurant/features/reservations/domain/reservation.dart';
import 'package:furaha_restaurant/features/tables/domain/restaurant_table.dart';
import 'package:material_ui/material_ui.dart';

/// Petite pastille arrondie qui affiche un statut.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.colors});

  final String label;
  final StatusColors colors;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: colors.foreground),
        ),
      ),
    );
  }
}

/// Pastille du statut d'une commande.
class OrderStatusPill extends StatelessWidget {
  const OrderStatusPill(this.status, {super.key});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) => StatusPill(
    label: status.label,
    colors: StatusPalette.order(status, Theme.of(context).colorScheme),
  );
}

/// Pastille de l'état d'une table.
class TableStatusPill extends StatelessWidget {
  const TableStatusPill(this.status, {super.key});

  final TableStatus status;

  @override
  Widget build(BuildContext context) => StatusPill(
    label: status.label,
    colors: StatusPalette.table(status, Theme.of(context).colorScheme),
  );
}

/// Pastille du statut d'une réservation.
class ReservationStatusPill extends StatelessWidget {
  const ReservationStatusPill(this.status, {super.key});

  final ReservationStatus status;

  @override
  Widget build(BuildContext context) => StatusPill(
    label: status.label,
    colors: StatusPalette.reservation(status, Theme.of(context).colorScheme),
  );
}
