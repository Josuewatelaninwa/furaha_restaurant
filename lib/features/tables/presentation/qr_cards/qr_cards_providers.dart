import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/features/tables/application/guest_wifi_controller.dart';
import 'package:furaha_restaurant/features/tables/data/tables_repository.dart';
import 'package:furaha_restaurant/features/tables/presentation/qr_cards/qr_card_document.dart';

/// Les polices et le logo des cartes, lus une seule fois.
final qrCardResourcesProvider = FutureProvider<QrCardResources>(
  (ref) => QrCardResources.load(rootBundle),
);

/// Les cartes QR de toutes les tables, en PDF, fabriquées dans l'app à
/// partir de la liste des tables (GET /tables, avec le lien de chaque QR
/// code). Elles se refont si les tables ou le Wi-Fi changent.
final qrCardsProvider = FutureProvider.autoDispose<Uint8List>((ref) async {
  final tables = await ref.watch(tablesProvider.future);
  final resources = await ref.watch(qrCardResourcesProvider.future);
  final wifi = await ref.watch(guestWifiProvider.future);
  return buildQrCardsPdf(tables: tables, resources: resources, wifi: wifi);
});

/// La carte QR d'une seule table (son identifiant), par exemple après avoir
/// régénéré son QR code.
final tableQrCardProvider = FutureProvider.autoDispose.family<Uint8List, int>((
  ref,
  tableId,
) async {
  final tables = await ref.watch(tablesProvider.future);
  final resources = await ref.watch(qrCardResourcesProvider.future);
  final wifi = await ref.watch(guestWifiProvider.future);
  return buildQrCardsPdf(
    tables: [
      for (final table in tables)
        if (table.id == tableId) table,
    ],
    resources: resources,
    wifi: wifi,
  );
});
