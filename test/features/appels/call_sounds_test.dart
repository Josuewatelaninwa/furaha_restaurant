import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/core/audio/sound_player.dart';
import 'package:furaha_restaurant/core/realtime/realtime_client.dart';
import 'package:furaha_restaurant/features/appels/application/call_sounds.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';

import '../../helpers/fakes.dart';

/// Il y a 30 secondes (l'heure des tests est fixée au 3 décembre, 9 h UTC).
const justNow = '2026-12-03T08:59:30.000000Z';

/// Le message temps réel d'un nouvel appel.
RealtimeEvent callCreated({
  int id = 1,
  String type = 'serveur',
  String statut = 'en_attente',
  String createdAt = justNow,
}) => RealtimeEvent(
  name: 'appel.cree',
  data: {
    'appel': serviceCallJson(
      id: id,
      type: type,
      statut: statut,
      createdAt: createdAt,
    ),
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSoundPlayer player;
  late FakeCallSoundsStore store;

  setUp(() {
    player = FakeSoundPlayer();
    store = FakeCallSoundsStore();
  });

  /// Un conteneur avec un compte connecté au rôle [role] (`null` : personne).
  ProviderContainer containerFor({String? role = 'serveur'}) =>
      ProviderContainer.test(
        overrides: [
          ...testOverrides(
            server: FakeServer(),
            storage: FakeTokenStorage(),
            soundPlayer: player,
            callSoundsStore: store,
          ),
          currentUserProvider.overrideWithValue(
            role == null ? null : User.fromJson(userJson(role: role)),
          ),
        ],
      );

  void receive(ProviderContainer container, RealtimeEvent event) =>
      container.read(callSoundAlertsProvider).onEvent(event);

  test('un son par nouvel appel, différent selon le type', () {
    final container = containerFor();
    receive(container, callCreated(id: 1));
    receive(container, callCreated(id: 2, type: 'addition'));
    expect(player.played, [AppSound.waiterCall, AppSound.billRequest]);
  });

  test('jamais deux fois le son du même appel', () {
    final container = containerFor();
    receive(container, callCreated(id: 7));
    receive(container, callCreated(id: 7));
    // Sa prise en charge ne sonne pas non plus.
    receive(
      container,
      RealtimeEvent(
        name: 'appel.traite',
        data: {'appel': serviceCallJson(id: 7, statut: 'traite')},
      ),
    );
    expect(player.played, [AppSound.waiterCall]);
  });

  test('appels anciens ou déjà traités (rafale à la reconnexion) : '
      'aucun son', () {
    final container = containerFor();
    // Créé il y a 10 minutes.
    receive(container, callCreated(id: 1, createdAt: '2026-12-03T08:50:00Z'));
    receive(container, callCreated(id: 2, statut: 'traite'));
    receive(container, RealtimeEvent.reconnected());
    expect(player.played, isEmpty);
  });

  test('réglage « Sons des appels » coupé : aucun son, et le choix est '
      'retenu', () async {
    final container = containerFor();
    await container
        .read(callSoundsEnabledProvider.notifier)
        .setEnabled(enabled: false);
    expect(store.saved, isFalse);

    receive(container, callCreated(id: 1));
    expect(player.played, isEmpty);

    // Rallumé : les nouveaux appels sonnent de nouveau.
    await container
        .read(callSoundsEnabledProvider.notifier)
        .setEnabled(enabled: true);
    receive(container, callCreated(id: 2));
    expect(player.played, [AppSound.waiterCall]);
  });

  test('réglage coupé enregistré sur l’appareil : silence dès '
      'l’ouverture', () {
    store.saved = false;
    receive(containerFor(), callCreated(id: 1));
    expect(player.played, isEmpty);
  });

  test('cuisine, ou personne de connecté : aucun son', () {
    receive(containerFor(role: 'cuisinier'), callCreated(id: 1));
    receive(containerFor(role: null), callCreated(id: 2));
    expect(player.played, isEmpty);
  });

  test('caisse et administration entendent les appels', () {
    receive(containerFor(role: 'caissier'), callCreated(id: 1));
    receive(containerFor(role: 'admin'), callCreated(id: 2, type: 'addition'));
    expect(player.played, [AppSound.waiterCall, AppSound.billRequest]);
  });

  test('navigateur : « Activer les sons » proposé une fois par session', () {
    final container = ProviderContainer.test(
      overrides: [
        ...testOverrides(
          server: FakeServer(),
          storage: FakeTokenStorage(),
          soundPlayer: player,
          soundNeedsUnlock: true,
        ),
        currentUserProvider.overrideWithValue(
          User.fromJson(userJson(role: 'caissier')),
        ),
      ],
    );
    expect(container.read(soundUnlockPromptProvider), isTrue);
    container.read(soundUnlockPromptProvider.notifier).dismiss();
    expect(container.read(soundUnlockPromptProvider), isFalse);
  });

  test('les deux sons sont embarqués et pèsent moins de 50 Ko', () async {
    for (final sound in AppSound.values) {
      final bytes = await rootBundle.load(sound.asset);
      expect(bytes.lengthInBytes, lessThan(50 * 1024), reason: sound.asset);
      // En-tête d'un fichier WAV.
      expect(String.fromCharCodes(bytes.buffer.asUint8List(0, 4)), 'RIFF');
    }
  });
}
