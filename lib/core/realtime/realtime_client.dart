import 'dart:async';

import 'package:dart_pusher_channels/dart_pusher_channels.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/config/app_config.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/network/api_request.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';

/// Un message reçu en temps réel (par exemple `commande.creee`).
class RealtimeEvent {
  /// Pas de `const` ici : chaque message doit être un objet distinct, pour
  /// que Riverpod prévienne les écrans même si deux messages se ressemblent.
  RealtimeEvent({required this.name, this.data = const {}});

  /// Message spécial de l'app : la connexion vient d'être rétablie. Les
  /// messages manqués ne sont pas renvoyés par le serveur : les écrans
  /// rechargent leurs listes.
  RealtimeEvent.reconnected() : name = reconnectedName, data = const {};

  static const reconnectedName = 'connexion.retablie';

  /// Nom exact de l'événement côté backend (voir CLAUDE.md).
  final String name;
  final Map<String, dynamic> data;
}

/// État de la connexion temps réel.
enum RealtimeStatus {
  /// Pas de temps réel : REVERB_APP_KEY absente, ou personne de connecté.
  disabled,
  connecting,
  connected,

  /// Connexion perdue : l'app réessaie toute seule.
  offline,
}

/// Le client temps réel, vu par le reste de l'app. Les tests le remplacent
/// par un faux qui envoie les messages qu'on veut.
abstract interface class RealtimeClient {
  Stream<RealtimeEvent> get events;
  Stream<RealtimeStatus> get status;
  void dispose();
}

/// Les canaux à écouter selon le rôle. Le backend refuse (erreur 403) les
/// appels au cuisinier, et les réservations (qui contiennent le téléphone
/// des clients) à tous sauf le serveur et l'admin.
List<String> channelsFor(UserRole role) => [
  'private-commandes',
  if (role != UserRole.cuisinier) 'private-appels',
  if (role == UserRole.serveur || role == UserRole.admin)
    'private-reservations',
];

/// Le client Reverb, avec le paquet dart_pusher_channels.
class PusherRealtimeClient implements RealtimeClient {
  PusherRealtimeClient({
    required AppConfig config,
    required Dio dio,
    required UserRole role,
  }) {
    final options = PusherChannelsOptions.fromHost(
      scheme: config.reverb.webSocketScheme,
      host: config.reverbHost,
      port: config.reverb.port,
      key: config.reverb.appKey,
      shouldSupplyMetadataQueries: true,
      metadata: PusherChannelsOptionsMetadata.byDefault(),
    );
    _client = PusherChannelsClient.websocket(
      options: options,
      // En cas d'erreur, on prévient l'écran puis on réessaie (le paquet
      // espace les tentatives).
      connectionErrorHandler: (exception, trace, refresh) {
        if (_status.isClosed) {
          return;
        }
        _status.add(RealtimeStatus.offline);
        refresh();
      },
      minimumReconnectDelayDuration: const Duration(seconds: 3),
    );
    final authorization = DioChannelAuthorizationDelegate(dio);
    final channels = [
      for (final name in channelsFor(role))
        _client.privateChannel(name, authorizationDelegate: authorization),
    ];
    for (final channel in channels) {
      _subscriptions.add(channel.bindToAll().listen(_onChannelEvent));
    }
    _subscriptions
      ..add(
        _client.onConnectionEstablished.listen((_) {
          // À chaque (re)connexion, on se réabonne aux canaux.
          for (final channel in channels) {
            channel.subscribeIfNotUnsubscribed();
          }
          if (_connectedOnce) {
            _events.add(RealtimeEvent.reconnected());
          }
          _connectedOnce = true;
        }),
      )
      ..add(_client.lifecycleStream.listen(_onLifecycle));
    _status.add(RealtimeStatus.connecting);
    unawaited(_client.connect());
  }

  late final PusherChannelsClient _client;
  final _events = StreamController<RealtimeEvent>.broadcast();
  final _status = StreamController<RealtimeStatus>.broadcast();
  final _subscriptions = <StreamSubscription<Object?>>[];
  var _connectedOnce = false;

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  Stream<RealtimeStatus> get status => _status.stream;

  void _onChannelEvent(ChannelReadEvent event) {
    // Les messages internes du protocole (pusher:…) ne concernent pas l'app.
    if (event.name.startsWith('pusher')) {
      return;
    }
    _events.add(
      RealtimeEvent(
        name: event.name,
        data: event.tryGetDataAsMap() ?? const {},
      ),
    );
  }

  void _onLifecycle(PusherChannelsClientLifeCycleState state) {
    final status = switch (state) {
      PusherChannelsClientLifeCycleState.establishedConnection =>
        RealtimeStatus.connected,
      PusherChannelsClientLifeCycleState.pendingConnection ||
      PusherChannelsClientLifeCycleState.reconnecting =>
        RealtimeStatus.connecting,
      PusherChannelsClientLifeCycleState.connectionError ||
      PusherChannelsClientLifeCycleState.disconnected ||
      PusherChannelsClientLifeCycleState.inactive => RealtimeStatus.offline,
      _ => null,
    };
    if (status != null && !_status.isClosed) {
      _status.add(status);
    }
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _client.dispose();
    unawaited(_events.close());
    unawaited(_status.close());
  }
}

/// Autorise l'abonnement aux canaux privés : POST /broadcasting/auth, avec
/// le client HTTP de l'app (donc le token de la session, et le même
/// traitement des erreurs que les autres requêtes).
class DioChannelAuthorizationDelegate
    implements
        EndpointAuthorizableChannelAuthorizationDelegate<
          PrivateChannelAuthorizationData
        > {
  DioChannelAuthorizationDelegate(this._dio);

  final Dio _dio;

  @override
  EndpointAuthFailedCallback? get onAuthFailed => null;

  @override
  Future<PrivateChannelAuthorizationData> authorizationData(
    String socketId,
    String channelName,
  ) async {
    final json = await requestJson(
      () => _dio.post<Object?>(
        '/broadcasting/auth',
        data: {'socket_id': socketId, 'channel_name': channelName},
      ),
    );
    return PrivateChannelAuthorizationData(
      authKey: parseApi(() => json.requireString('auth')),
    );
  }
}

/// Crée le client temps réel d'un rôle. Les tests remplacent cette fabrique.
final realtimeClientFactoryProvider =
    Provider<RealtimeClient? Function(UserRole role)>((ref) {
      final config = ref.watch(appConfigProvider);
      final dio = ref.watch(dioProvider);
      return (role) => config.realtimeEnabled
          ? PusherRealtimeClient(config: config, dio: dio, role: role)
          : null;
    });

/// Le client temps réel de la session en cours : créé à la connexion,
/// fermé à la déconnexion.
final realtimeClientProvider = Provider<RealtimeClient?>((ref) {
  // On ne suit que le rôle : une simple mise à jour du profil ne doit pas
  // couper et rouvrir la connexion.
  final role = ref.watch(currentUserProvider.select((user) => user?.role));
  if (role == null) {
    return null;
  }
  final client = ref.watch(realtimeClientFactoryProvider)(role);
  ref.onDispose(() => client?.dispose());
  return client;
});

/// Les messages temps réel, un par un.
final realtimeEventsProvider = StreamProvider<RealtimeEvent>((ref) {
  final client = ref.watch(realtimeClientProvider);
  return client?.events ?? const Stream.empty();
});

/// L'état de la connexion temps réel.
final realtimeStatusProvider = StreamProvider<RealtimeStatus>((ref) {
  final client = ref.watch(realtimeClientProvider);
  return client?.status ?? Stream.value(RealtimeStatus.disabled);
});
