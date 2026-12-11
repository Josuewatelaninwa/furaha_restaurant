import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/clock.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/core/storage/token_storage.dart';
import 'package:furaha_restaurant/features/auth/data/auth_repository.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/restaurant/application/restaurant_controller.dart';

// L'horloge vivait ici en F1 : on la réexporte pour les fichiers qui
// l'importent encore depuis ce fichier.
export 'package:furaha_restaurant/core/clock.dart' show clockProvider;

/// Les états possibles de la session.
///
/// `sealed` : la liste ci-dessous est complète, et le compilateur vérifie
/// qu'un `switch` traite bien tous les cas.
sealed class AuthState {
  const AuthState();
}

/// Au démarrage : on vérifie la session enregistrée sur le téléphone.
final class AuthChecking extends AuthState {
  const AuthChecking();
}

/// Le serveur n'a pas pu être joint au démarrage. On garde le token et on
/// propose de réessayer : une coupure réseau ne doit jamais déconnecter.
final class AuthStartupError extends AuthState {
  const AuthStartupError(this.message);

  final String message;
}

/// Personne n'est connecté. [message] explique pourquoi, s'il y a lieu
/// (session expirée, compte désactivé…).
final class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated({this.message});

  final String? message;
}

/// Un membre du personnel est connecté.
final class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.user);

  final User user;
}

/// Le contrôleur de session : connexion, déconnexion, reprise au démarrage.
///
/// C'est un `Notifier` de Riverpod : il garde un [AuthState], et chaque
/// changement de `state` met à jour les écrans et la navigation.
class AuthController extends Notifier<AuthState> {
  static const sessionExpiredMessage =
      'Votre session a expiré. Reconnectez-vous.';
  static const accountDisabledMessage = 'Compte désactivé.';

  @override
  AuthState build() {
    // Le client HTTP lève ce signal quand un token est refusé (401).
    final signal = ref.watch(unauthorizedSignalProvider);
    void onUnauthorized() => unawaited(onSessionExpired());
    signal.addListener(onUnauthorized);
    ref.onDispose(() => signal.removeListener(onUnauthorized));
    return const AuthChecking();
  }

  AuthRepository get _repository => ref.read(authRepositoryProvider);
  TokenStorage get _storage => ref.read(tokenStorageProvider);
  SessionHolder get _session => ref.read(sessionHolderProvider);
  DateTime _now() => ref.read(clockProvider)();

  /// Au démarrage : reprend la session enregistrée si elle est encore valable.
  Future<void> restoreSession() async {
    state = const AuthChecking();
    final saved = await _storage.read();
    if (saved == null) {
      state = const AuthUnauthenticated();
      return;
    }
    if (saved.isExpiredAt(_now())) {
      await _forget();
      state = const AuthUnauthenticated(message: sessionExpiredMessage);
      return;
    }

    _session.current = saved;
    // Les réglages du restaurant se chargent pendant que l'on vérifie le
    // compte : les deux requêtes partent ensemble.
    final restaurant = _refreshRestaurant();
    try {
      final user = await _repository.me();
      await restaurant;
      await _enterAs(user);
    } on UnknownRoleException catch (error) {
      await _forget();
      state = AuthUnauthenticated(message: error.message);
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        // Token expiré ou révoqué (déconnexion de tous les appareils,
        // compte désactivé, mot de passe changé…).
        await _forget();
        state = const AuthUnauthenticated(message: sessionExpiredMessage);
      } else {
        // Réseau coupé, délai dépassé ou erreur du serveur : on garde la
        // session et l'écran de démarrage propose de réessayer.
        state = AuthStartupError(error.message);
      }
    }
  }

  /// Connexion avec e-mail et mot de passe.
  ///
  /// En cas d'échec, lève une [ApiException] que l'écran affiche telle quelle
  /// (« Identifiants invalides. », « Compte désactivé. »…).
  Future<void> login({required String email, required String password}) async {
    final LoginResult result;
    try {
      result = await _repository.login(email: email.trim(), password: password);
    } on UnknownRoleException catch (error) {
      throw ApiException(kind: ApiErrorKind.unexpected, message: error.message);
    }
    _session.current = result.session;
    try {
      await _storage.save(result.session);
    } on Exception {
      // Enregistrement impossible sur ce téléphone : la session fonctionne
      // quand même, mais il faudra se reconnecter au prochain lancement.
    }
    // Avant d'ouvrir les écrans : devise, fuseau et modes de paiement du
    // serveur (en cas d'échec, ceux du cache ou de la configuration).
    await _refreshRestaurant();
    state = AuthAuthenticated(result.user);
  }

  /// Déconnexion : l'app oublie la session tout de suite (l'écran de
  /// connexion s'affiche sans attendre), puis prévient le serveur.
  Future<void> logout() async {
    final token = _session.current?.token;
    state = const AuthUnauthenticated();
    await _forget();
    if (token == null) {
      return;
    }
    try {
      await _repository.logout(token);
    } on ApiException {
      // Token déjà invalide ou réseau coupé : le téléphone l'a oublié,
      // c'est l'essentiel. Le serveur le fera expirer de lui-même.
    }
  }

  /// Revérifie la session, par exemple quand l'app revient au premier plan.
  Future<void> refreshSession() async {
    if (state is! AuthAuthenticated) {
      return;
    }
    final saved = _session.current;
    if (saved != null && saved.isExpiredAt(_now())) {
      state = const AuthUnauthenticated(message: sessionExpiredMessage);
      await _forget();
      return;
    }
    try {
      final user = await _repository.me();
      if (state is AuthAuthenticated) {
        await _enterAs(user);
      }
    } on UnknownRoleException catch (error) {
      state = AuthUnauthenticated(message: error.message);
      await _forget();
    } on ApiException {
      // 401 : déjà traité par le signal (voir onSessionExpired).
      // Réseau coupé : on garde la session, on réessaiera plus tard.
    }
  }

  /// Remplace la fiche de la personne connectée par [user], telle que
  /// l'API vient de la renvoyer (par exemple après un changement de photo
  /// de profil). Tous les écrans qui affichent la personne connectée se
  /// mettent à jour aussitôt.
  ///
  /// Ignoré si personne n'est connecté ou s'il s'agit d'un autre compte :
  /// on ne change jamais d'utilisateur par ce chemin.
  void updateUser(User user) {
    final current = state;
    if (current is AuthAuthenticated && current.user.id == user.id) {
      state = AuthAuthenticated(user);
    }
  }

  /// Appelé quand le serveur refuse le token d'une requête (réponse 401).
  Future<void> onSessionExpired() async {
    if (state is! AuthAuthenticated) {
      return;
    }
    state = const AuthUnauthenticated(message: sessionExpiredMessage);
    await _forget();
  }

  Future<void> _enterAs(User user) async {
    if (!user.actif) {
      await _forget();
      state = const AuthUnauthenticated(message: accountDisabledMessage);
      return;
    }
    state = AuthAuthenticated(user);
  }

  /// Recharge les réglages du restaurant (GET /restaurant). Ne lève jamais
  /// d'erreur : voir RestaurantController.refresh.
  Future<void> _refreshRestaurant() =>
      ref.read(restaurantSettingsProvider.notifier).refresh();

  /// Oublie la session : en mémoire et dans le stockage chiffré.
  Future<void> _forget() async {
    _session.current = null;
    await _storage.clear();
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

/// Le membre du personnel connecté, ou `null` si personne ne l'est.
///
/// Raccourci pour les écrans, qui n'ont pas à connaître les états de la
/// session.
final currentUserProvider = Provider<User?>((ref) {
  final auth = ref.watch(authControllerProvider);
  return auth is AuthAuthenticated ? auth.user : null;
});
