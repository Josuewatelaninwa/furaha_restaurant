import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Une session de connexion : le token donné par l'API et sa date d'expiration.
class StoredSession {
  const StoredSession({required this.token, this.expiresAt});

  /// Le token Sanctum, envoyé dans l'en-tête `Authorization: Bearer …`.
  final String token;

  /// Fin de validité du token (12 h après la connexion).
  /// `null` si le serveur n'impose pas d'expiration.
  final DateTime? expiresAt;

  /// Vrai si le token n'est plus valable à l'instant [now].
  bool isExpiredAt(DateTime now) {
    final end = expiresAt;
    return end != null && !now.isBefore(end);
  }
}

/// Où l'on range la session sur le téléphone.
///
/// C'est une « interface » : l'app utilise [SecureTokenStorage], les tests
/// utilisent un faux stockage en mémoire.
abstract interface class TokenStorage {
  Future<StoredSession?> read();
  Future<void> save(StoredSession session);
  Future<void> clear();
}

/// Stockage chiffré, basé sur flutter_secure_storage.
///
/// Sur Android, les données sont chiffrées avec une clé gardée par le système
/// (Keystore) : une autre app ne peut pas lire le token.
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'auth_token';
  static const _expiresAtKey = 'auth_expires_at';

  final FlutterSecureStorage _storage;

  @override
  Future<StoredSession?> read() async {
    try {
      final token = await _storage.read(key: _tokenKey);
      if (token == null || token.isEmpty) {
        return null;
      }
      final expiresAt = await _storage.read(key: _expiresAtKey);
      return StoredSession(
        token: token,
        expiresAt: expiresAt == null ? null : DateTime.tryParse(expiresAt),
      );
    } on Exception {
      // Stockage illisible (par exemple après une restauration sur un autre
      // téléphone) : on repart de zéro, l'utilisateur se reconnectera.
      await clear();
      return null;
    }
  }

  @override
  Future<void> save(StoredSession session) async {
    await _storage.write(key: _tokenKey, value: session.token);
    final expiresAt = session.expiresAt;
    if (expiresAt == null) {
      await _storage.delete(key: _expiresAtKey);
    } else {
      await _storage.write(
        key: _expiresAtKey,
        value: expiresAt.toUtc().toIso8601String(),
      );
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _expiresAtKey);
    } on Exception {
      // Rien de plus à faire : la session est de toute façon oubliée en mémoire.
    }
  }
}

/// Session gardée en mémoire pendant que l'app tourne, pour que le client
/// HTTP ajoute le token à chaque requête sans relire le stockage chiffré.
class SessionHolder {
  StoredSession? current;
}

/// Le stockage utilisé par l'app. Les tests le remplacent par un faux.
final tokenStorageProvider = Provider<TokenStorage>(
  (ref) => SecureTokenStorage(),
);

/// La session en mémoire, partagée entre le client HTTP et la session.
final sessionHolderProvider = Provider<SessionHolder>((ref) => SessionHolder());
