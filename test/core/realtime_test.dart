import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/realtime_scope.dart';
import 'package:furaha_restaurant/core/config/app_config.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/realtime/realtime_client.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';

import '../helpers/fakes.dart';

void main() {
  group('Configuration de Reverb', () {
    test('sans clé publique : pas de temps réel', () {
      expect(testConfig.realtimeEnabled, isFalse);
    });

    test('hôte de l’API par défaut, schémas http(s) acceptés', () {
      const config = AppConfig(
        apiBaseUrl: 'http://10.0.2.2:8000/api/v1',
        reverb: ReverbConfig(appKey: 'cle-publique', scheme: 'https'),
      );
      expect(config.realtimeEnabled, isTrue);
      expect(config.reverbHost, '10.0.2.2');
      expect(config.reverb.webSocketScheme, 'wss');
      expect(const ReverbConfig(scheme: 'http').webSocketScheme, 'ws');
    });

    test('le cuisinier n’écoute pas les appels (403 sinon)', () {
      expect(channelsFor(UserRole.cuisinier), ['private-commandes']);
      expect(channelsFor(UserRole.caissier), [
        'private-commandes',
        'private-appels',
      ]);
    });
  });

  test('autorisation des canaux privés : POST /broadcasting/auth', () async {
    final server = FakeServer()
      ..on(
        'POST',
        '/broadcasting/auth',
        const FakeResponse(200, {'auth': 'cle:signature'}),
      );
    final container = ProviderContainer.test(
      overrides: testOverrides(server: server, storage: FakeTokenStorage()),
    );

    final delegate = DioChannelAuthorizationDelegate(
      container.read(dioProvider),
    );
    final data = await delegate.authorizationData('123.456', 'private-appels');

    expect(data.authKey, 'cle:signature');
    expect(server.requestsTo('POST', '/broadcasting/auth').single.data, {
      'socket_id': '123.456',
      'channel_name': 'private-appels',
    });
  });

  group('Notifications', () {
    User user(UserRole role, {int id = 1}) => User(
      id: id,
      name: 'Amani Test',
      email: 'amani@furaha.test',
      role: role,
      actif: true,
    );

    RealtimeEvent orderEvent(
      String name, {
      String statut = 'a_valider',
      String origine = 'qr',
      String? ancienStatut,
    }) => RealtimeEvent(
      name: name,
      data: {
        'commande': orderJson(id: 5, statut: statut, origine: origine),
        'ancien_statut': ?ancienStatut,
      },
    );

    test('nouvelle commande QR : serveur et admin, avec « Voir »', () {
      final notice = noticeFor(
        orderEvent('commande.creee'),
        user(UserRole.serveur),
      );
      expect(notice?.message, 'Nouvelle commande par QR code · Table 1');
      expect(notice?.route, '/serveur/commandes/5');
      expect(
        noticeFor(orderEvent('commande.creee'), user(UserRole.admin))?.route,
        '/admin/commandes/5',
      );
      expect(
        noticeFor(orderEvent('commande.creee'), user(UserRole.caissier)),
        isNull,
      );
    });

    test('commande prête : seulement pour son serveur', () {
      final event = orderEvent(
        'commande.statut-modifie',
        statut: 'prete',
        origine: 'serveur',
      );
      expect(
        noticeFor(event, user(UserRole.serveur))?.message,
        'Commande prête · Table 1',
      );
      expect(noticeFor(event, user(UserRole.serveur, id: 2)), isNull);
    });

    test('cuisine : commande validée qui arrive en cuisine', () {
      final event = orderEvent(
        'commande.statut-modifie',
        statut: 'en_attente',
        ancienStatut: 'a_valider',
      );
      expect(
        noticeFor(event, user(UserRole.cuisinier))?.message,
        'Nouvelle commande en cuisine · Table 1',
      );
    });

    test('appel d’une table', () {
      final event = RealtimeEvent(
        name: 'appel.cree',
        data: {'appel': serviceCallJson(type: 'addition')},
      );
      final notice = noticeFor(event, user(UserRole.serveur));
      expect(notice?.message, 'Table 3 demande l’addition.');
      expect(notice?.route, '/serveur/appels');
      expect(noticeFor(event, user(UserRole.cuisinier)), isNull);
    });

    test('message illisible : aucune notification, aucune erreur', () {
      final event = RealtimeEvent(name: 'commande.creee', data: {'x': 1});
      expect(noticeFor(event, user(UserRole.serveur)), isNull);
    });
  });
}
