import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/app.dart';
import 'package:furaha_restaurant/app/theme/app_theme.dart';
import 'package:furaha_restaurant/app/widgets/media/user_avatar.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/media/photo_picker.dart';
import 'package:furaha_restaurant/core/riverpod_retry.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/profil/application/profile_photo.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';

// Les photos de profil : lecture de photo_url, avatars avec ou sans photo,
// envoi et retrait (POST et DELETE /me/photo, /users/{id}/photo), droits
// selon le rôle.
void main() {
  const myPhoto = 'http://api.test/storage/avatars/1-a1b2.jpg';
  const neemaPhoto = 'http://api.test/storage/avatars/2-c3d4.jpg';

  User user(Map<String, dynamic> json) => User.fromJson(json);

  /// Les images affichées dont l'adresse est [url] (même décodées à la
  /// taille affichée, c'est-à-dire enveloppées dans un ResizeImage).
  Iterable<Image> imagesOf(WidgetTester tester, String url, {Finder? within}) {
    final images = within == null
        ? find.byType(Image)
        : find.descendant(of: within, matching: find.byType(Image));
    return tester.widgetList<Image>(images).where((image) {
      final provider = image.image;
      final network = provider is ResizeImage
          ? provider.imageProvider
          : provider;
      return network is NetworkImage && network.url == url;
    });
  }

  /// Le volet « Mon compte ».
  final sheet = find.byType(BottomSheet);

  group('modèle', () {
    test('photo_url : l’adresse de la photo, sinon null', () {
      expect(user(userJson(photoUrl: myPhoto)).photoUrl, myPhoto);
      expect(user(userJson()).photoUrl, isNull);
      // Champ absent (ancienne version de l'API) ou vide : pas de photo.
      expect(user(userJson()..remove('photo_url')).photoUrl, isNull);
      expect(user(userJson(photoUrl: '')).photoUrl, isNull);
      expect(
        () => user({...userJson(), 'photo_url': 42}),
        throwsFormatException,
      );
    });

    test('droits : chacun sa photo, l’administration toutes', () {
      final serveur = user(userJson());
      final collegue = user(userJson(id: 2, role: 'cuisinier'));
      final admin = user(userJson(id: 3, role: 'admin'));

      expect(canEditProfilePhoto(me: serveur, account: serveur), isTrue);
      expect(canEditProfilePhoto(me: collegue, account: collegue), isTrue);
      expect(canEditProfilePhoto(me: serveur, account: collegue), isFalse);
      expect(canEditProfilePhoto(me: admin, account: collegue), isTrue);
      expect(canEditProfilePhoto(me: null, account: serveur), isFalse);
    });

    test('réglages de la galerie : 512 px et JPEG à 80 % pour un profil', () {
      expect(PhotoPickSettings.profile.maxSide, 512);
      expect(PhotoPickSettings.profile.quality, 80);
      // La photo d'un plat ne change pas.
      expect(PhotoPickSettings.dish.maxSide, 1600);
      expect(PhotoPickSettings.dish.quality, 85);
    });
  });

  group('avatar', () {
    testWidgets('avec photo : l’adresse de l’API, initiales en attendant', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Center(
            child: UserAvatar(name: 'Amani Test', seed: 1, imageUrl: myPhoto),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(imagesOf(tester, myPhoto), hasLength(1));
      // Dans les tests, aucune image ne se télécharge : les initiales
      // restent affichées à la place, comme pendant un chargement raté.
      expect(find.text('AT'), findsOneWidget);
    });

    testWidgets('sans photo : les initiales seulement', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Center(child: UserAvatar(name: 'Amani Test', seed: 1)),
        ),
      );

      expect(find.text('AT'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });
  });

  group('Mon compte', () {
    late FakeServer server;
    late FakePhotoPicker picker;

    setUp(() {
      picker = FakePhotoPicker();
      server = FakeServer()
        ..on('GET', '/me', FakeResponse(200, {'data': userJson()}))
        ..on('GET', '/tables', const FakeResponse(200, {'data': []}))
        ..on('GET', '/orders', FakeResponse(200, pageJson([])))
        ..on('GET', '/service-calls', FakeResponse(200, pageJson([])))
        ..on('GET', '/reservations', FakeResponse(200, pageJson([])))
        ..on('GET', '/menu-items', FakeResponse(200, pageJson([])))
        ..on('GET', '/categories', const FakeResponse(200, {'data': []}));
    });

    Future<ProviderContainer> pumpApp(
      WidgetTester tester, {
      double width = 800,
    }) async {
      tester.view
        ..physicalSize = Size(width, 1600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: noAutomaticRetry,
          overrides: testOverrides(
            server: server,
            storage: FakeTokenStorage(validSession),
            photoPicker: picker,
          ),
          child: const FurahaApp(),
        ),
      );
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(tester.element(find.byType(FurahaApp)));
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> openAccount(WidgetTester tester) async {
      await tap(tester, find.byTooltip('Mon compte').first);
      expect(sheet, findsOneWidget);
    }

    testWidgets('sans photo : initiales et « Choisir une photo »', (
      tester,
    ) async {
      await pumpApp(tester);
      await openAccount(tester);

      expect(
        find.descendant(of: sheet, matching: find.text('AT')),
        findsOneWidget,
      );
      expect(find.text('Choisir une photo'), findsOneWidget);
      expect(find.text('Prendre une photo'), findsOneWidget);
      // Rien à retirer.
      expect(find.text('Retirer la photo'), findsNothing);
    });

    testWidgets('avec photo : l’avatar affiche la photo de l’API', (
      tester,
    ) async {
      server.on(
        'GET',
        '/me',
        FakeResponse(200, {'data': userJson(photoUrl: myPhoto)}),
      );
      await pumpApp(tester);
      await openAccount(tester);

      expect(imagesOf(tester, myPhoto, within: sheet), hasLength(1));
      expect(find.text('Changer la photo'), findsOneWidget);
      expect(find.text('Retirer la photo'), findsOneWidget);
    });

    testWidgets('envoyer sa photo : POST /me/photo, avatar mis à jour', (
      tester,
    ) async {
      server.on(
        'POST',
        '/me/photo',
        FakeResponse(200, {'data': userJson(photoUrl: myPhoto)}),
      );
      picker.next = PickedPhoto(onePixelPng);
      final container = await pumpApp(tester);
      await openAccount(tester);

      await tap(tester, find.text('Choisir une photo'));

      // La galerie, réglée pour une photo de profil (512 px, 80 %).
      expect(picker.sources, [PhotoSource.gallery]);
      expect(picker.settings.single, same(PhotoPickSettings.profile));
      // Envoi « multipart », champ « photo », au vrai format du fichier.
      final form =
          server.requestsTo('POST', '/me/photo').single.data as FormData;
      final file = form.files.single;
      expect(file.key, 'photo');
      expect(file.value.filename, 'photo.png');
      expect(file.value.contentType.toString(), 'image/png');
      // Jamais la route de l'administration pour sa propre photo.
      expect(
        server.requests.where((r) => r.path.startsWith('/users')),
        isEmpty,
      );

      // Tout de suite à l'écran : la nouvelle adresse, et la personne
      // connectée mise à jour pour toute l'app.
      expect(find.text('Photo enregistrée.'), findsOneWidget);
      expect(imagesOf(tester, myPhoto, within: sheet), hasLength(1));
      expect(container.read(currentUserProvider)?.photoUrl, myPhoto);
      expect(find.text('Retirer la photo'), findsOneWidget);

      // Le volet rouvert garde la photo.
      await tester.tapAt(const Offset(400, 20));
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      await openAccount(tester);
      expect(imagesOf(tester, myPhoto, within: sheet), hasLength(1));
    });

    testWidgets('photo prise à l’appareil photo', (tester) async {
      server.on(
        'POST',
        '/me/photo',
        FakeResponse(200, {'data': userJson(photoUrl: myPhoto)}),
      );
      picker.next = PickedPhoto(onePixelPng);
      await pumpApp(tester);
      await openAccount(tester);

      await tap(tester, find.text('Prendre une photo'));

      expect(picker.sources, [PhotoSource.camera]);
      expect(picker.settings.single, same(PhotoPickSettings.profile));
      expect(server.requestsTo('POST', '/me/photo'), hasLength(1));
    });

    testWidgets('retirer sa photo : confirmation, DELETE /me/photo', (
      tester,
    ) async {
      server
        ..on(
          'GET',
          '/me',
          FakeResponse(200, {'data': userJson(photoUrl: myPhoto)}),
        )
        ..on('DELETE', '/me/photo', FakeResponse(200, {'data': userJson()}));
      final container = await pumpApp(tester);
      await openAccount(tester);

      await tap(tester, find.text('Retirer la photo'));
      expect(find.text('Retirer la photo$nbsp?'), findsOneWidget);
      // Annuler : rien n'est envoyé.
      await tap(tester, find.text('Annuler'));
      expect(server.requestsTo('DELETE', '/me/photo'), isEmpty);

      await tap(tester, find.text('Retirer la photo'));
      await tap(tester, find.widgetWithText(FilledButton, 'Retirer'));

      expect(server.requestsTo('DELETE', '/me/photo'), hasLength(1));
      expect(find.text('Photo retirée.'), findsOneWidget);
      expect(imagesOf(tester, myPhoto), isEmpty);
      expect(
        find.descendant(of: sheet, matching: find.text('AT')),
        findsOneWidget,
      );
      expect(container.read(currentUserProvider)?.photoUrl, isNull);
      expect(find.text('Retirer la photo'), findsNothing);
    });

    testWidgets('photo refusée par l’API (422) : son message, rien ne change', (
      tester,
    ) async {
      const refusal = 'La photo est illisible ou endommagée.';
      server.on(
        'POST',
        '/me/photo',
        const FakeResponse(422, {
          'message': refusal,
          'errors': {
            'photo': [refusal],
          },
        }),
      );
      picker.next = PickedPhoto(onePixelPng);
      final container = await pumpApp(tester);
      await openAccount(tester);

      await tap(tester, find.text('Choisir une photo'));

      expect(find.text(refusal), findsOneWidget);
      expect(container.read(currentUserProvider)?.photoUrl, isNull);
      expect(find.text('Photo enregistrée.'), findsNothing);
    });

    testWidgets('format non accepté : expliqué tout de suite, aucun envoi', (
      tester,
    ) async {
      // Un GIF : reconnu à sa signature « GIF89a », refusé par l'API.
      picker.next = PickedPhoto(
        Uint8List.fromList([0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 0, 0]),
      );
      await pumpApp(tester);
      await openAccount(tester);

      await tap(tester, find.text('Choisir une photo'));

      expect(find.textContaining('Format non accepté'), findsOneWidget);
      expect(server.requestsTo('POST', '/me/photo'), isEmpty);
    });

    testWidgets('galerie inaccessible : un message clair', (tester) async {
      picker.error = Exception('Accès refusé');
      await pumpApp(tester);
      await openAccount(tester);

      await tap(tester, find.text('Choisir une photo'));

      expect(
        find.textContaining('Impossible d’ouvrir les photos'),
        findsOneWidget,
      );
      expect(server.requestsTo('POST', '/me/photo'), isEmpty);
    });

    testWidgets('petit téléphone (360 pixels) : rien ne déborde', (
      tester,
    ) async {
      server.on(
        'GET',
        '/me',
        FakeResponse(200, {'data': userJson(photoUrl: myPhoto)}),
      );
      await pumpApp(tester, width: 360);
      await openAccount(tester);

      expect(find.text('Retirer la photo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final role in ['serveur', 'cuisinier', 'caissier']) {
      testWidgets('$role : change sa propre photo, sans écran des comptes', (
        tester,
      ) async {
        server
          ..on('GET', '/me', FakeResponse(200, {'data': userJson(role: role)}))
          ..on(
            'POST',
            '/me/photo',
            FakeResponse(200, {
              'data': userJson(role: role, photoUrl: myPhoto),
            }),
          );
        picker.next = PickedPhoto(onePixelPng);
        await pumpApp(tester);

        // Pas d'onglet « Comptes » hors de l'administration.
        expect(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Comptes'),
          ),
          findsNothing,
        );

        await openAccount(tester);
        await tap(tester, find.text('Choisir une photo'));

        expect(server.requestsTo('POST', '/me/photo'), hasLength(1));
        expect(
          server.requests.where((r) => r.path.startsWith('/users')),
          isEmpty,
        );
        expect(find.text('Photo enregistrée.'), findsOneWidget);
      });
    }
  });

  group('Comptes (administration)', () {
    late FakeServer server;
    late FakePhotoPicker picker;

    Map<String, dynamic> usersPage({String? neema}) => pageJson([
      userJson(role: 'admin'),
      userJson(
        id: 2,
        name: 'Neema Kahindo',
        email: 'neema@furaha.test',
        role: 'caissier',
        photoUrl: neema,
      ),
    ]);

    setUp(() {
      picker = FakePhotoPicker();
      server = FakeServer()
        ..on('GET', '/me', FakeResponse(200, {'data': userJson(role: 'admin')}))
        ..on('GET', '/stats/summary', FakeResponse(200, statsSummaryJson()))
        ..on(
          'GET',
          '/stats/sales-by-day',
          FakeResponse(200, salesByDayJson([0, 0, 0, 0, 0, 0, 0])),
        )
        ..on('GET', '/stats/top-items', FakeResponse(200, topItemsJson()))
        ..on('GET', '/orders', FakeResponse(200, pageJson([])))
        ..on('GET', '/service-calls', FakeResponse(200, pageJson([])))
        ..on('GET', '/reservations', FakeResponse(200, pageJson([])))
        ..on('GET', '/users', FakeResponse(200, usersPage(neema: neemaPhoto)));
    });

    Future<ProviderContainer> pumpApp(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(800, 1600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: noAutomaticRetry,
          overrides: testOverrides(
            server: server,
            storage: FakeTokenStorage(validSession),
            photoPicker: picker,
          ),
          child: const FurahaApp(),
        ),
      );
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(tester.element(find.byType(FurahaApp)));
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> openStaff(WidgetTester tester) async {
      await tap(
        tester,
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Comptes'),
        ),
      );
    }

    final dialog = find.byType(Dialog);

    testWidgets('liste : photo si le compte en a une, sinon initiales', (
      tester,
    ) async {
      await pumpApp(tester);
      await openStaff(tester);

      // Neema a une photo ; l'administrateur (Amani Test) n'en a pas.
      expect(imagesOf(tester, neemaPhoto), hasLength(1));
      expect(find.text('AT'), findsOneWidget);
    });

    testWidgets('changer la photo d’un compte : POST /users/{id}/photo', (
      tester,
    ) async {
      const newPhoto = 'http://api.test/storage/avatars/2-e5f6.jpg';
      server.on(
        'POST',
        '/users/2/photo',
        FakeResponse(200, {
          'data': userJson(
            id: 2,
            name: 'Neema Kahindo',
            email: 'neema@furaha.test',
            role: 'caissier',
            photoUrl: newPhoto,
          ),
        }),
      );
      picker.next = PickedPhoto(onePixelPng);
      final container = await pumpApp(tester);
      await openStaff(tester);
      final listLoads = server.requestsTo('GET', '/users').length;

      await tap(tester, find.text('Neema Kahindo'));
      expect(find.text('Photo de profil'), findsOneWidget);
      // Le serveur renverra désormais la nouvelle photo dans la liste.
      server.on('GET', '/users', FakeResponse(200, usersPage(neema: newPhoto)));
      await tap(tester, find.text('Changer la photo'));

      expect(picker.settings.single, same(PhotoPickSettings.profile));
      final form =
          server.requestsTo('POST', '/users/2/photo').single.data as FormData;
      expect(form.files.single.key, 'photo');
      expect(server.requestsTo('POST', '/me/photo'), isEmpty);
      // Dans le formulaire, tout de suite.
      expect(find.text('Photo enregistrée.'), findsOneWidget);
      expect(imagesOf(tester, newPhoto, within: dialog), hasLength(1));
      // La liste derrière est rechargée.
      expect(server.requestsTo('GET', '/users').length, greaterThan(listLoads));
      // La photo d'un autre compte ne touche pas la personne connectée.
      expect(container.read(currentUserProvider)?.photoUrl, isNull);

      await tap(tester, find.text('Annuler'));
      expect(imagesOf(tester, newPhoto), hasLength(1));
      expect(imagesOf(tester, neemaPhoto), isEmpty);
    });

    testWidgets('retirer la photo d’un compte : DELETE /users/{id}/photo', (
      tester,
    ) async {
      server.on(
        'DELETE',
        '/users/2/photo',
        FakeResponse(200, {
          'data': userJson(
            id: 2,
            name: 'Neema Kahindo',
            email: 'neema@furaha.test',
            role: 'caissier',
          ),
        }),
      );
      await pumpApp(tester);
      await openStaff(tester);

      await tap(tester, find.text('Neema Kahindo'));
      server.on('GET', '/users', FakeResponse(200, usersPage()));
      await tap(tester, find.text('Retirer la photo'));
      await tap(tester, find.widgetWithText(FilledButton, 'Retirer'));

      expect(server.requestsTo('DELETE', '/users/2/photo'), hasLength(1));
      expect(find.text('Photo retirée.'), findsOneWidget);
      expect(
        find.descendant(of: dialog, matching: find.text('NK')),
        findsOneWidget,
      );
      await tap(tester, find.text('Annuler'));
      expect(imagesOf(tester, neemaPhoto), isEmpty);
    });

    testWidgets('refus du serveur (403) : « Accès interdit. » affiché', (
      tester,
    ) async {
      server.on(
        'POST',
        '/users/2/photo',
        const FakeResponse(403, {'message': 'Accès interdit.'}),
      );
      picker.next = PickedPhoto(onePixelPng);
      await pumpApp(tester);
      await openStaff(tester);

      await tap(tester, find.text('Neema Kahindo'));
      await tap(tester, find.text('Changer la photo'));

      expect(
        find.descendant(of: dialog, matching: find.text('Accès interdit.')),
        findsOneWidget,
      );
      expect(imagesOf(tester, neemaPhoto, within: dialog), hasLength(1));
    });

    testWidgets('son propre compte : /me/photo, et Mon compte à jour', (
      tester,
    ) async {
      server.on(
        'POST',
        '/me/photo',
        FakeResponse(200, {'data': userJson(role: 'admin', photoUrl: myPhoto)}),
      );
      picker.next = PickedPhoto(onePixelPng);
      final container = await pumpApp(tester);
      await openStaff(tester);

      await tap(tester, find.text('Amani Test (vous)'));
      await tap(tester, find.text('Choisir une photo'));

      expect(server.requestsTo('POST', '/me/photo'), hasLength(1));
      expect(server.requestsTo('POST', '/users/1/photo'), isEmpty);
      expect(container.read(currentUserProvider)?.photoUrl, myPhoto);
    });
  });
}
