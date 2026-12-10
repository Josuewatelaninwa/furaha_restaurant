import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/app.dart';
import 'package:furaha_restaurant/core/audio/sound_player.dart';
import 'package:furaha_restaurant/core/realtime/realtime_client.dart';
import 'package:furaha_restaurant/core/riverpod_retry.dart';

import '../../helpers/fakes.dart';

// Temps réel et appels, dans l'app entière, avec un faux client Reverb.
void main() {
  late FakeServer server;
  late FakeRealtimeClient realtime;

  setUp(() {
    server = FakeServer()
      ..on('GET', '/me', FakeResponse(200, {'data': userJson()}))
      ..on(
        'GET',
        '/tables',
        FakeResponse(200, {
          'data': [tableJson()],
        }),
      )
      ..on('GET', '/orders', FakeResponse(200, pageJson(const [])))
      ..on('GET', '/service-calls', FakeResponse(200, pageJson(const [])));
    realtime = FakeRealtimeClient();
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    FakeSoundPlayer? soundPlayer,
    FakeCallSoundsStore? callSoundsStore,
    bool soundNeedsUnlock = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: noAutomaticRetry,
        overrides: testOverrides(
          server: server,
          storage: FakeTokenStorage(validSession),
          realtime: realtime,
          soundPlayer: soundPlayer,
          callSoundsStore: callSoundsStore,
          soundNeedsUnlock: soundNeedsUnlock,
        ),
        child: const FurahaApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('commande QR reçue : notification, pastille, puis « Voir »', (
    tester,
  ) async {
    await pumpApp(tester);
    final qrOrder = orderJson(id: 5, statut: 'a_valider', origine: 'qr');
    server
      ..on('GET', '/orders', FakeResponse(200, pageJson([qrOrder])))
      ..on('GET', '/orders/5', FakeResponse(200, {'data': qrOrder}));
    final ordersBefore = server.requestsTo('GET', '/orders').length;

    realtime.emit('commande.creee', {'commande': qrOrder});
    await tester.pumpAndSettle();

    expect(
      find.text('Nouvelle commande par QR code · Table 1'),
      findsOneWidget,
    );
    // La pastille de l'onglet Commandes a été rechargée.
    expect(server.requestsTo('GET', '/orders').length, ordersBefore + 1);

    await tap(tester, find.text('Voir'));
    expect(find.text('Valider la commande'), findsOneWidget);
    expect(find.text('Refuser la commande'), findsOneWidget);
  });

  testWidgets('le détail ouvert se met à jour tout seul', (tester) async {
    final order = orderJson(id: 6, statut: 'en_attente');
    server
      ..on('GET', '/orders', FakeResponse(200, pageJson([order])))
      ..on('GET', '/orders/6', FakeResponse(200, {'data': order}));
    await pumpApp(tester);
    await tap(tester, find.text('Commandes'));
    await tap(tester, find.text('Table 1'));
    expect(find.text('En attente'), findsWidgets);

    realtime.emit('commande.statut-modifie', {
      'commande': orderJson(id: 6, statut: 'en_preparation'),
      'ancien_statut': 'en_attente',
    });
    await tester.pumpAndSettle();

    expect(find.text('En préparation'), findsWidgets);
    expect(server.requestsTo('GET', '/orders/6'), hasLength(1));
  });

  testWidgets('appel d’une table : notification, puis « Je m’en occupe »', (
    tester,
  ) async {
    await pumpApp(tester);
    final call = serviceCallJson(id: 4);
    server
      ..on('GET', '/service-calls', FakeResponse(200, pageJson([call])))
      ..on(
        'PATCH',
        '/service-calls/4/handle',
        FakeResponse(200, {
          'data': serviceCallJson(
            id: 4,
            statut: 'traite',
            traiteParNom: 'Amani Test',
          ),
        }),
      );

    realtime.emit('appel.cree', {'appel': call});
    await tester.pumpAndSettle();
    expect(find.text('Table 3 appelle un serveur.'), findsOneWidget);

    await tap(tester, find.text('Voir'));
    expect(find.text('Appel d’un serveur'), findsOneWidget);
    expect(find.text('depuis 5 min'), findsOneWidget);

    server.on('GET', '/service-calls', FakeResponse(200, pageJson(const [])));
    await tap(tester, find.text('Je m’en occupe'));

    expect(server.requestsTo('PATCH', '/service-calls/4/handle'), hasLength(1));
    expect(find.text('Appel pris en charge.'), findsOneWidget);
    expect(find.text('Aucun appel en attente.'), findsOneWidget);
  });

  testWidgets('appels des tables : un son par appel, jamais deux fois', (
    tester,
  ) async {
    final player = FakeSoundPlayer();
    await pumpApp(tester, soundPlayer: player);
    // Appels créés il y a 30 secondes (l'heure des tests est 9 h UTC).
    const justNow = '2026-12-03T08:59:30.000000Z';
    final call = serviceCallJson(id: 8, createdAt: justNow);

    realtime.emit('appel.cree', {'appel': call});
    await tester.pumpAndSettle();
    expect(find.text('Table 3 appelle un serveur.'), findsOneWidget);
    expect(player.played, [AppSound.waiterCall]);

    // Le même appel reçu une seconde fois : pas de second son.
    realtime.emit('appel.cree', {'appel': call});
    await tester.pumpAndSettle();
    expect(player.played, [AppSound.waiterCall]);

    // Les bandeaux restent 6 secondes chacun, l'un après l'autre.
    for (var i = 0; i < 2; i++) {
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
    }
    realtime.emit('appel.cree', {
      'appel': serviceCallJson(id: 9, type: 'addition', createdAt: justNow),
    });
    await tester.pumpAndSettle();
    expect(find.text('Table 3 demande l’addition.'), findsOneWidget);
    expect(player.played, [AppSound.waiterCall, AppSound.billRequest]);
  });

  testWidgets('Mon compte : « Sons des appels » coupe le son, pas le '
      'bandeau', (tester) async {
    final player = FakeSoundPlayer();
    final store = FakeCallSoundsStore();
    await pumpApp(tester, soundPlayer: player, callSoundsStore: store);

    await tap(tester, find.byTooltip('Mon compte'));
    await tap(tester, find.text('Sons des appels'));
    expect(store.saved, isFalse);

    realtime.emit('appel.cree', {
      'appel': serviceCallJson(id: 8, createdAt: '2026-12-03T08:59:30Z'),
    });
    await tester.pumpAndSettle();
    expect(find.text('Table 3 appelle un serveur.'), findsOneWidget);
    expect(player.played, isEmpty);
  });

  testWidgets('navigateur : « Activer les sons » une fois, puis un son de '
      'confirmation', (tester) async {
    final player = FakeSoundPlayer();
    await pumpApp(tester, soundPlayer: player, soundNeedsUnlock: true);

    expect(find.text('Activer les sons'), findsOneWidget);
    await tap(tester, find.text('Activer les sons'));
    expect(player.played, [AppSound.waiterCall]);
    expect(find.text('Activer les sons'), findsNothing);
  });

  testWidgets('appel déjà pris (409) : le message de l’API est affiché', (
    tester,
  ) async {
    server
      ..on(
        'GET',
        '/service-calls',
        FakeResponse(200, pageJson([serviceCallJson(id: 4)])),
      )
      ..on(
        'PATCH',
        '/service-calls/4/handle',
        const FakeResponse(409, {
          'message': 'Cet appel a déjà été pris en charge.',
        }),
      );
    await pumpApp(tester);
    await tap(tester, find.text('Appels'));

    await tap(tester, find.text('Je m’en occupe'));

    expect(find.text('Cet appel a déjà été pris en charge.'), findsOneWidget);
  });

  testWidgets('connexion perdue : bandeau, puis rechargement au retour', (
    tester,
  ) async {
    await pumpApp(tester);

    realtime.setStatus(RealtimeStatus.offline);
    await tester.pumpAndSettle();
    expect(find.textContaining('Temps réel interrompu'), findsOneWidget);

    final tablesBefore = server.requestsTo('GET', '/tables').length;
    realtime
      ..setStatus(RealtimeStatus.connected)
      ..emitReconnected();
    await tester.pumpAndSettle();

    expect(find.textContaining('Temps réel interrompu'), findsNothing);
    expect(server.requestsTo('GET', '/tables').length, tablesBefore + 1);
  });

  testWidgets('déconnexion : le client temps réel est fermé', (tester) async {
    server.on('POST', '/logout', const FakeResponse(204));
    await pumpApp(tester);

    await tap(tester, find.byTooltip('Mon compte'));
    await tap(tester, find.text('Se déconnecter'));

    expect(find.text('Se connecter'), findsOneWidget);
    expect(realtime.disposed, isTrue);
  });
}
