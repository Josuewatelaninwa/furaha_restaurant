import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/routes.dart';
import 'package:furaha_restaurant/core/audio/sound_player.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';
import 'package:furaha_restaurant/core/realtime/realtime_client.dart';
import 'package:furaha_restaurant/features/appels/data/call_sounds_store.dart';
import 'package:furaha_restaurant/features/appels/domain/service_call.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';

// Les sons des appels des tables : quand un client appelle un serveur ou
// demande l'addition, le personnel connecté (serveur, caisse,
// administration) entend un son, en plus de la vibration et du bandeau.
//
// Les appels arrivent par le temps réel déjà en place (événement
// « appel.cree » du canal private-appels, voir RealtimeScope) : aucun
// second canal.

// --- Réglage « Sons des appels » --------------------------------------------

final callSoundsStoreProvider = Provider<CallSoundsStore>(
  (ref) => SharedPreferencesCallSoundsStore(),
);

/// Le réglage lu au lancement (dans main.dart), avant d'afficher l'app : un
/// appel reçu dès l'ouverture respecte déjà le choix enregistré.
final initialCallSoundsEnabledProvider = Provider<bool>((ref) => true);

/// « Sons des appels » : activé par défaut, modifiable dans Mon compte,
/// retenu sur l'appareil.
class CallSoundsController extends Notifier<bool> {
  @override
  bool build() => ref.watch(initialCallSoundsEnabledProvider);

  Future<void> setEnabled({required bool enabled}) async {
    if (enabled == state) {
      return;
    }
    state = enabled;
    await ref.read(callSoundsStoreProvider).save(enabled: enabled);
  }
}

final callSoundsEnabledProvider = NotifierProvider<CallSoundsController, bool>(
  CallSoundsController.new,
);

// --- Quand sonner ------------------------------------------------------------

/// Le son d'un appel : un son différent pour chaque type.
AppSound callSound(ServiceCallType type) => switch (type) {
  ServiceCallType.serveur => AppSound.waiterCall,
  ServiceCallType.addition => AppSound.billRequest,
};

/// Fait sonner les nouveaux appels, une seule fois chacun.
///
/// Un appel sonne seulement si :
/// - le message est « appel.cree » (un nouvel appel, pas sa prise en
///   charge) et l'appel est encore en attente ;
/// - quelqu'un est connecté avec un rôle qui reçoit les appels (serveur,
///   caisse, administration ; jamais la cuisine) ;
/// - le réglage « Sons des appels » est activé ;
/// - cet appel n'a pas déjà sonné (mémoire des numéros d'appel) ;
/// - il date de moins de [maxAge] : un appel ancien qui arriverait en rafale
///   à la reconnexion reste silencieux (il apparaît dans la liste, rechargée
///   par l'API, sans bruit).
class CallSoundAlerts {
  CallSoundAlerts(this._ref);

  /// Âge au-delà duquel un appel ne sonne plus.
  static const maxAge = Duration(minutes: 2);

  final Ref _ref;

  /// Les numéros des appels déjà entendus pendant cette session.
  final _heard = <int>{};

  /// Joue le son de [event] s'il annonce un appel à entendre. Renvoie le son
  /// joué, ou `null` s'il n'y en a pas.
  AppSound? onEvent(RealtimeEvent event) {
    if (event.name != 'appel.cree') {
      return null;
    }
    final user = _ref.read(currentUserProvider);
    if (user == null || !AppRoutes.rolesWithCalls.contains(user.role)) {
      return null;
    }
    if (!_ref.read(callSoundsEnabledProvider)) {
      return null;
    }
    final ServiceCall call;
    try {
      call = ServiceCall.fromJson(event.data.requireMap('appel'));
    } on FormatException {
      return null;
    }
    if (call.statut != ServiceCallStatus.enAttente || !_heard.add(call.id)) {
      return null;
    }
    final createdAt = call.createdAt;
    final now = _ref.read(clockProvider)();
    if (createdAt != null && now.difference(createdAt) > maxAge) {
      return null;
    }
    final sound = callSound(call.type);
    unawaited(_ref.read(soundPlayerProvider).play(sound));
    return sound;
  }
}

final callSoundAlertsProvider = Provider<CallSoundAlerts>((ref) {
  // Une nouvelle session (connexion, autre compte) repart d'une mémoire
  // vide. Après la déconnexion, plus aucun son : onEvent vérifie qu'un
  // compte est connecté.
  ref.watch(currentUserProvider.select((user) => user?.id));
  return CallSoundAlerts(ref);
});

// --- Navigateur : « Activer les sons » ----------------------------------------

/// Faut-il proposer « Activer les sons » ?
///
/// Dans un navigateur (Chrome…), le son reste bloqué tant que l'utilisateur
/// n'a pas touché la page. On le propose donc une fois en début de session
/// (à chaque connexion), aux rôles qui reçoivent les appels, si les sons
/// sont activés. Sur téléphone, jamais.
class SoundUnlockController extends Notifier<bool> {
  @override
  bool build() {
    final role = ref.watch(currentUserProvider.select((user) => user?.role));
    return ref.watch(soundNeedsUnlockProvider) &&
        role != null &&
        AppRoutes.rolesWithCalls.contains(role) &&
        ref.read(callSoundsEnabledProvider);
  }

  /// « Plus tard » : la proposition ne revient pas pendant cette session.
  void dismiss() => state = false;

  /// « Activer les sons » : le toucher débloque le son ; un premier son
  /// confirme qu'il marche.
  Future<void> unlock() async {
    state = false;
    await ref.read(soundPlayerProvider).play(AppSound.waiterCall);
  }
}

final soundUnlockPromptProvider = NotifierProvider<SoundUnlockController, bool>(
  SoundUnlockController.new,
);
