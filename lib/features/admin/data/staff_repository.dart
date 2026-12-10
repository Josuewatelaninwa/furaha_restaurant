import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/media/photo_picker.dart';
import 'package:furaha_restaurant/core/media/photo_upload.dart';
import 'package:furaha_restaurant/core/network/api_client.dart';
import 'package:furaha_restaurant/core/network/api_request.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';

/// Ce que l'administration saisit pour créer ou modifier un compte.
class StaffAccountInput {
  const StaffAccountInput({
    required this.name,
    required this.email,
    required this.role,
    required this.actif,
    this.password,
    this.passwordConfirmation,
  });

  final String name;
  final String email;
  final UserRole role;
  final bool actif;

  /// Obligatoire à la création ; à la modification, `null` garde l'ancien.
  final String? password;
  final String? passwordConfirmation;

  Map<String, Object> toJson() => {
    'name': name,
    'email': email,
    'role': role.apiValue,
    'actif': actif,
    if (password case final password?) ...{
      'password': password,
      'password_confirmation': passwordConfirmation ?? '',
    },
  };
}

/// Les comptes du personnel (GET, POST, PATCH, DELETE /users, admin).
class StaffRepository {
  StaffRepository(this._dio);

  final Dio _dio;

  /// GET /users, triés par nom (100 au plus : la limite de l'API, bien
  /// au-delà de l'équipe d'un restaurant).
  Future<List<User>> list({UserRole? role}) async {
    final json = await requestJson(
      () => _dio.get<Object?>(
        '/users',
        queryParameters: {
          'sort': 'name',
          'per_page': 100,
          'role': ?role?.apiValue,
        },
      ),
    );
    return parseApi(
      () => [for (final item in json.mapList('data')) _user(item)],
    );
  }

  /// POST /users (sans [id]) ou PATCH /users/{id}.
  Future<User> save(StaffAccountInput input, {int? id}) async {
    final json = await requestJson(
      () => id == null
          ? _dio.post<Object?>('/users', data: input.toJson())
          : _dio.patch<Object?>('/users/$id', data: input.toJson()),
    );
    return parseApi(() => _user(json.requireMap('data')));
  }

  /// DELETE /users/{id}.
  Future<void> delete(int id) =>
      requestVoid(() => _dio.delete<Object?>('/users/$id'));

  /// POST /users/{id}/photo (admin) : change la photo de profil d'un
  /// compte. Envoi « multipart », champ `photo`.
  Future<User> uploadPhoto(int id, PickedPhoto photo) async {
    final json = await requestJson(
      () => _dio.post<Object?>(
        '/users/$id/photo',
        data: FormData.fromMap({'photo': photoMultipart(photo)}),
      ),
    );
    return parseApi(() => _user(json.requireMap('data')));
  }

  /// DELETE /users/{id}/photo (admin) : retire la photo d'un compte.
  Future<User> deletePhoto(int id) async {
    final json = await requestJson(
      () => _dio.delete<Object?>('/users/$id/photo'),
    );
    return parseApi(() => _user(json.requireMap('data')));
  }

  /// Un rôle inconnu de cette version de l'app est traité comme une
  /// réponse illisible (message « Réponse inattendue du serveur »).
  static User _user(Map<String, dynamic> json) {
    try {
      return User.fromJson(json);
    } on UnknownRoleException catch (error) {
      throw FormatException('Rôle inconnu : $error');
    }
  }
}

final staffRepositoryProvider = Provider<StaffRepository>(
  (ref) => StaffRepository(ref.watch(dioProvider)),
);

/// Les comptes, éventuellement filtrés par rôle (`null` : tous).
final staffProvider = FutureProvider.autoDispose.family<List<User>, UserRole?>(
  (ref, role) => ref.watch(staffRepositoryProvider).list(role: role),
);
