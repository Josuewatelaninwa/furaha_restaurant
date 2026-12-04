import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/features/tables/domain/guest_wifi.dart';
import 'package:furaha_restaurant/features/tables/domain/qr_link_check.dart';
import 'package:furaha_restaurant/features/tables/domain/restaurant_table.dart';
import 'package:furaha_restaurant/features/tables/presentation/qr_cards/qr_card_document.dart';

import '../../helpers/fakes.dart';

RestaurantTable table(int id, int numero, {String? url}) =>
    RestaurantTable.fromJson(
      tableJson(
        id: id,
        numero: numero,
        qrUrl: url ?? 'http://192.168.1.10:8000/t/jeton$id',
      ),
    );

/// Le nombre de pages d'un PDF non compressé.
int pageCount(List<int> pdf) =>
    RegExp(r'/Type\s*/Page[^s]').allMatches(String.fromCharCodes(pdf)).length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('les étapes : le Wi-Fi en premier s’il est indiqué', () {
    expect(qrCardSteps(3), hasLength(4));
    expect(qrCardSteps(3)[1], contains('table 3'));
    final steps = qrCardSteps(
      3,
      wifi: const GuestWifi(name: 'Furaha-Invites', password: 'bienvenue'),
    );
    expect(steps, hasLength(5));
    expect(
      steps.first,
      'Connectez-vous au Wi-Fi «${nbsp}Furaha-Invites$nbsp» '
      '(mot de passe$nbsp: bienvenue).',
    );
    expect(qrCardSteps(3, wifi: const GuestWifi(name: '  ')), hasLength(4));
  });

  test('liens que les clients ne pourront pas ouvrir', () {
    expect(isLocalOnlyUrl('http://localhost:8000/t/a'), isTrue);
    expect(isLocalOnlyUrl('http://127.0.0.1:8000/t/a'), isTrue);
    expect(isLocalOnlyUrl('http://10.0.2.2:8000/t/a'), isTrue);
    expect(isLocalOnlyUrl('http://[::1]:8000/t/a'), isTrue);
    expect(isLocalOnlyUrl('http://192.168.1.10:8000/t/a'), isFalse);
    expect(isLocalOnlyUrl('https://furaha.example/t/a'), isFalse);
    expect(
      firstLocalOnlyQrUrl([
        table(1, 1),
        table(2, 2, url: 'http://127.0.0.1:8000/t/b'),
      ]),
      'http://127.0.0.1:8000/t/b',
    );
    expect(firstLocalOnlyQrUrl([table(1, 1)]), isNull);
  });

  test('deux cartes par feuille, rangées par numéro', () async {
    final resources = await QrCardResources.load(rootBundle);
    final tables = [table(1, 12), table(2, 1), table(3, 7)];
    expect(printableTables(tables).map((t) => t.numero), [1, 7, 12]);

    final pdf = await buildQrCardsPdf(
      tables: tables,
      resources: resources,
      compress: false,
    );
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
    expect(pageCount(pdf), 2);

    // Sans lien de QR code, rien à imprimer : une page le dit.
    final empty = await buildQrCardsPdf(
      tables: [RestaurantTable.fromJson(tableJson())],
      resources: resources,
      compress: false,
    );
    expect(pageCount(empty), 1);
  });
}
