import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Les sons de l'app : fichiers WAV courts de assets/sounds/ (déclarés dans
/// pubspec.yaml, fabriqués par tool/generer_sons.py, libres de droits).
///
/// Les chemins ne sont écrits qu'ici.
enum AppSound {
  /// Une table appelle un serveur : « ding-dong » descendant (0,6 s).
  waiterCall('assets/sounds/appel-serveur.wav'),

  /// Une table demande l'addition : trois notes montantes (0,6 s).
  billRequest('assets/sounds/demande-addition.wav');

  const AppSound(this.asset);

  final String asset;
}

/// Joue les sons de l'app.
///
/// C'est une interface : l'app utilise [AudioplayersSoundPlayer], les tests
/// un faux lecteur qui note les sons demandés.
abstract interface class SoundPlayer {
  /// Joue [sound]. Ne lève jamais d'erreur : un son qui ne part pas (haut-
  /// parleur coupé, navigateur qui bloque le son…) ne doit pas gêner l'app.
  Future<void> play(AppSound sound);
}

/// Joue les sons avec le paquet audioplayers, qui passe par le lecteur audio
/// du téléphone (ou du navigateur).
class AudioplayersSoundPlayer implements SoundPlayer {
  Future<AudioPlayer>? _player;

  /// Un son de notification, et non de la musique :
  /// - Android : volume des notifications (muet si le téléphone est en mode
  ///   silencieux ou vibreur), et la musique d'une autre app baisse le temps
  ///   du son au lieu de s'arrêter ;
  /// - iOS : catégorie « ambient », qui respecte le bouton silencieux et se
  ///   mélange aux autres sons.
  static final _context = AudioContext(
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.notification,
      audioFocus: AndroidAudioFocus.gainTransientMayDuck,
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  );

  @override
  Future<void> play(AppSound sound) async {
    try {
      // Un seul lecteur, préparé au premier son puis réutilisé.
      final player = await (_player ??= _create());
      await player.stop();
      await player.play(AssetSource(sound.asset));
    } catch (error) {
      // Toute erreur est avalée : la vibration et le bandeau suffisent.
      debugPrint('Son « ${sound.name} » non joué : $error');
    }
  }

  Future<AudioPlayer> _create() async {
    // Préfixe vide : les chemins de AppSound sont déjà complets
    // (« assets/sounds/… »), comme dans pubspec.yaml.
    final player = AudioPlayer()..audioCache = AudioCache(prefix: '');
    await player.setReleaseMode(ReleaseMode.stop);
    if (!kIsWeb) {
      await player.setAudioContext(_context);
    }
    return player;
  }

  Future<void> dispose() async {
    final player = await _player;
    await player?.dispose();
  }
}

final soundPlayerProvider = Provider<SoundPlayer>((ref) {
  final player = AudioplayersSoundPlayer();
  ref.onDispose(() => unawaited(player.dispose()));
  return player;
});

/// Vrai quand le son est bloqué tant que l'utilisateur n'a pas touché la
/// page : c'est la règle des navigateurs (Chrome…) pour la lecture
/// automatique. Les tests le remplacent pour simuler le web.
final soundNeedsUnlockProvider = Provider<bool>((ref) => kIsWeb);
