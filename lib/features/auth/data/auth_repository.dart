import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/media/photo_picker.dart';
import 'package:furaha_restaurant/core/media/photo_upload.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/core/network/api_request.dart';
import 'package:furaha_restaurant/core/storage/token_storage.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';

/// Résultat d'une connexion réussie.
class LoginResult {
  const LoginResult({required this.session, required this.user});

  final StoredSession session;
  final User user;
}

/// Les appels à l'API liés à la connexion.
///
/// Le « repository » est le seul endroit qui connaît les adresses et le format
/// JSON de l'API : les écrans et le contrôleur ne manipulent que des objets
/// Dart ([User], [StoredSession]) et des [ApiException].
class AuthRepository {
  AuthRepository(this._dio);

  final Dio _dio;

  /// POST /login → `{token, expires_at, user}` (pas d'enveloppe `data`).
  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    final json = await requestJson(
      () => _dio.post<Object?>(
        '/login',
        data: {'email': email, 'password': password},
      ),
    );
    final token = json['token'];
    final user = json['user'];
    final expiresAt = json['expires_at'];
    if (token is! String || token.isEmpty || user is! Map<String, dynamic>) {
      throw unexpectedResponse;
    }
    return LoginResult(
      session: StoredSession(
        token: token,
        expiresAt: expiresAt is String ? DateTime.tryParse(expiresAt) : null,
      ),
      user: _parseUser(user),
    );
  }

  /// GET /me → `{data: utilisateur}`.
  Future<User> me() async {
    final json = await requestJson(() => _dio.get<Object?>('/me'));
    return _userIn(json);
  }

  /// L'utilisateur d'une réponse `{data: utilisateur}`.
  User _userIn(Map<String, dynamic> json) {
    final user = json['data'];
    if (user is! Map<String, dynamic>) {
      throw unexpectedResponse;
    }
    return _parseUser(user);
  }

  /// POST /me/photo : change la photo de profil de la personne connectée
  /// (tous les rôles). Envoi « multipart », champ `photo` ; l'API renvoie
  /// `{data: utilisateur}` avec la nouvelle adresse `photo_url`.
  Future<User> uploadMyPhoto(PickedPhoto photo) async {
    final json = await requestJson(
      () => _dio.post<Object?>(
        '/me/photo',
        data: FormData.fromMap({'photo': photoMultipart(photo)}),
      ),
    );
    return _userIn(json);
  }

  /// DELETE /me/photo : retire la photo ; l'avatar revient aux initiales.
  Future<User> deleteMyPhoto() async {
    final json = await requestJson(() => _dio.delete<Object?>('/me/photo'));
    return _userIn(json);
  }

  /// POST /logout : révoque le token côté serveur.
  ///
  /// Le token est passé explicitement, car l'app l'a déjà oublié en mémoire
  /// au moment de cet appel.
  Future<void> logout(String token) => requestVoid(
    () => _dio.post<Object?>(
      '/logout',
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    ),
  );

  /// Lit un utilisateur. Laisse passer [UnknownRoleException], que le
  /// contrôleur traite à part ; un JSON incomplet devient une [ApiException].
  User _parseUser(Map<String, dynamic> json) =>
      parseApi(() => User.fromJson(json));
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(dioProvider)),
);
