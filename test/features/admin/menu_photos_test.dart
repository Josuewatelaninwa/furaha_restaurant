import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/app.dart';
import 'package:furaha_restaurant/app/widgets/media/photo_viewer_screen.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/media/photo_picker.dart';
import 'package:furaha_restaurant/core/riverpod_retry.dart';
import 'package:furaha_restaurant/features/menu/domain/menu.dart';
import 'package:furaha_restaurant/features/menu/presentation/widgets/menu_images.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';

// Les photos dans l'espace Administration : miniatures, visionneuse, envoi
// de la photo d'un plat, avatars des comptes.
void main() {
  const photoUrl = 'http://api.test/storage/menu/poulet.jpg';
  late FakeServer server;
  late FakePhotoPicker picker;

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
      ..on(
        'GET',
        '/categories',
        FakeResponse(200, {
          'data': [categoryJson()],
        }),
      )
      ..on(
        'GET',
        '/menu-items',
        FakeResponse(
          200,
          pageJson([
            menuItemJson(imageUrl: photoUrl),
            menuItemJson(id: 2, nom: 'Sambusa', prix: 2.5),
          ]),
        ),
      )
      ..on(
        'GET',
        '/users',
        FakeResponse(
          200,
          pageJson([
            userJson(role: 'admin'),
            userJson(
              id: 2,
              name: 'Neema Kahindo',
              email: 'neema@furaha.test',
              role: 'caissier',
            ),
          ]),
        ),
      );
  });

  Future<void> pumpApp(WidgetTester tester, {double width = 800}) async {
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
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder tab(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  Future<void> openMenu(WidgetTester tester) async {
    await pumpApp(tester);
    await tap(tester, tab('Menu'));
  }

  /// La requête multipart reçue par le faux serveur.
  FormData formSentTo(String path) =>
      server.requestsTo('POST', path).single.data as FormData;

  testWidgets('miniatures : la photo de l’API, sinon l’emplacement', (
    tester,
  ) async {
    await openMenu(tester);

    // Le plat illustré : son image vient de l'adresse donnée par l'API.
    final photos = tester.widgetList<Image>(find.byType(Image)).where((image) {
      final provider = image.image;
      final network = provider is ResizeImage
          ? provider.imageProvider
          : provider;
      return network is NetworkImage && network.url == photoUrl;
    });
    expect(photos, hasLength(1));
    // Le plat sans photo : l'emplacement, avec l'icône des plats.
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Sambusa'),
        matching: find.byIcon(dishPlaceholderIcon),
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('Agrandir la photo de Sambusa'), findsNothing);

    await tap(tester, find.byTooltip('Agrandir la photo de Poulet braisé'));
    expect(find.byType(PhotoViewerScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PhotoViewerScreen),
        matching: find.text('Poulet braisé'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('nouvelle photo d’un plat : multipart avec _method=PATCH', (
    tester,
  ) async {
    server.on(
      'POST',
      '/menu-items/1',
      FakeResponse(200, {'data': menuItemJson(imageUrl: photoUrl)}),
    );
    picker.next = PickedPhoto(onePixelPng);
    await openMenu(tester);

    await tap(tester, find.text('Poulet braisé'));
    expect(
      find.text('Pour remplacer la photo, choisissez-en une autre.'),
      findsOneWidget,
    );
    await tap(tester, find.text('Changer de photo'));
    expect(picker.sources, [PhotoSource.gallery]);
    expect(
      find.textContaining('Nouvelle photo (PNG, 1${nbsp}Ko)'),
      findsOneWidget,
    );

    await tap(tester, find.text('Enregistrer'));

    final form = formSentTo('/menu-items/1');
    expect(Map.fromEntries(form.fields), {
      'category_id': '1',
      'nom': 'Poulet braisé',
      'description': '',
      'prix': '12.50',
      'disponible': '1',
      '_method': 'PATCH',
    });
    final file = form.files.single;
    expect(file.key, 'image');
    expect(file.value.filename, 'photo.png');
    expect(file.value.contentType.toString(), 'image/png');
    expect(file.value.length, onePixelPng.length);
    expect(server.requestsTo('PATCH', '/menu-items/1'), isEmpty);
    expect(find.text('Poulet braisé est modifié.'), findsOneWidget);
  });

  testWidgets('nouveau plat avec photo prise à l’appareil : POST multipart', (
    tester,
  ) async {
    server.on(
      'POST',
      '/menu-items',
      FakeResponse(201, {
        'data': menuItemJson(id: 3, nom: 'Brochettes', imageUrl: photoUrl),
      }),
    );
    picker.next = PickedPhoto(onePixelPng);
    await openMenu(tester);

    await tap(tester, find.text('Nouveau plat'));
    expect(find.text('JPG, PNG ou WebP, 2${nbsp}Mo au plus.'), findsOneWidget);
    await tap(tester, find.text('Prendre une photo'));
    expect(picker.sources, [PhotoSource.camera]);
    await tester.enterText(
      find.widgetWithText(TextField, 'Nom du plat'),
      'Brochettes',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Prix'), '8');
    await tap(tester, find.text('Enregistrer'));

    final form = formSentTo('/menu-items');
    expect(Map.fromEntries(form.fields), containsPair('prix', '8.00'));
    expect(Map.fromEntries(form.fields).containsKey('_method'), isFalse);
    expect(form.files.single.key, 'image');
    expect(find.text('Brochettes est ajouté au menu.'), findsOneWidget);
  });

  testWidgets('photo trop lourde : expliqué tout de suite, rien n’est envoyé', (
    tester,
  ) async {
    picker.next = PickedPhoto(
      Uint8List(MenuPhotoRules.maxBytes + 1)..setAll(0, [0xFF, 0xD8, 0xFF]),
    );
    await openMenu(tester);

    await tap(tester, find.text('Sambusa'));
    await tap(tester, find.text('Choisir une photo'));

    expect(find.textContaining('pèse 2,1${nbsp}Mo'), findsOneWidget);
    expect(find.textContaining('Nouvelle photo'), findsNothing);
    expect(find.text('Annuler ce choix'), findsNothing);
    expect(server.requestsTo('POST', '/menu-items/2'), isEmpty);
  });

  testWidgets('galerie inaccessible : un message, le formulaire reste ouvert', (
    tester,
  ) async {
    picker.error = Exception('Accès refusé');
    await openMenu(tester);

    await tap(tester, find.text('Sambusa'));
    await tap(tester, find.text('Choisir une photo'));

    expect(
      find.textContaining('Impossible d’ouvrir les photos'),
      findsOneWidget,
    );
    expect(find.text('Modifier le plat'), findsOneWidget);
  });

  testWidgets('photo refusée par l’API (422) : l’erreur sous la photo', (
    tester,
  ) async {
    const refusal = 'Le fichier doit être une image.';
    server.on(
      'POST',
      '/menu-items/2',
      const FakeResponse(422, {
        'message': refusal,
        'errors': {
          'image': [refusal],
        },
      }),
    );
    picker.next = PickedPhoto(onePixelPng);
    await openMenu(tester);

    await tap(tester, find.text('Sambusa'));
    await tap(tester, find.text('Choisir une photo'));
    await tap(tester, find.text('Enregistrer'));

    expect(find.text(refusal), findsOneWidget);
    expect(find.text('Modifier le plat'), findsOneWidget);
  });

  testWidgets('formulaire d’un plat sur un petit téléphone : rien ne déborde', (
    tester,
  ) async {
    picker.next = PickedPhoto(onePixelPng);
    await pumpApp(tester, width: 360);
    await tap(tester, tab('Menu'));

    await tap(tester, find.text('Poulet braisé'));
    await tap(tester, find.text('Changer de photo'));

    expect(find.text('Annuler ce choix'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('retirer la photo d’un plat : confirmation, puis DELETE', (
    tester,
  ) async {
    server.on(
      'DELETE',
      '/menu-items/1/image',
      FakeResponse(200, {'data': menuItemJson()}),
    );
    await openMenu(tester);
    final menuLoads = server.requestsTo('GET', '/menu-items').length;

    await tap(tester, find.text('Poulet braisé'));
    expect(find.text('Retirer la photo'), findsOneWidget);

    // « Annuler » dans la confirmation : rien n'est envoyé.
    await tap(tester, find.text('Retirer la photo'));
    expect(find.text('Retirer la photo$nbsp?'), findsOneWidget);
    expect(
      find.text(
        'Poulet braisé s’affichera sans photo dans le menu. Vous pourrez en '
        'choisir une autre plus tard.',
      ),
      findsOneWidget,
    );
    await tap(tester, find.text('Annuler').last);
    expect(server.requestsTo('DELETE', '/menu-items/1/image'), isEmpty);

    await tap(tester, find.text('Retirer la photo'));
    await tap(tester, find.text('Retirer la photo').last);

    expect(server.requestsTo('DELETE', '/menu-items/1/image'), hasLength(1));
    // Le formulaire reste ouvert, sans photo ; le menu est rechargé.
    expect(find.text('Modifier le plat'), findsOneWidget);
    expect(find.text('Retirer la photo'), findsNothing);
    expect(find.text('Choisir une photo'), findsOneWidget);
    expect(find.text('JPG, PNG ou WebP, 2${nbsp}Mo au plus.'), findsOneWidget);
    expect(server.requestsTo('GET', '/menu-items').length, menuLoads + 1);
  });

  testWidgets('retrait refusé par l’API : son message sous la photo', (
    tester,
  ) async {
    server.on(
      'DELETE',
      '/menu-items/1/image',
      const FakeResponse(403, {
        'message': 'Action réservée à l’administration.',
      }),
    );
    await openMenu(tester);
    await tap(tester, find.text('Poulet braisé'));
    await tap(tester, find.text('Retirer la photo'));
    await tap(tester, find.text('Retirer la photo').last);

    expect(find.text('Action réservée à l’administration.'), findsOneWidget);
    // La photo est toujours là : on peut réessayer.
    expect(find.text('Retirer la photo'), findsOneWidget);
  });

  testWidgets('« Retirer la photo » : seulement pour un plat illustré', (
    tester,
  ) async {
    picker.next = PickedPhoto(onePixelPng);
    await openMenu(tester);

    // Plat sans photo : rien à retirer.
    await tap(tester, find.text('Sambusa'));
    expect(find.text('Retirer la photo'), findsNothing);
    await tap(tester, find.text('Annuler'));

    // Nouvelle photo choisie : « Annuler ce choix » remplace le bouton.
    await tap(tester, find.text('Poulet braisé'));
    await tap(tester, find.text('Changer de photo'));
    expect(find.text('Annuler ce choix'), findsOneWidget);
    expect(find.text('Retirer la photo'), findsNothing);
  });

  testWidgets(
    'cuisine : disponibilité seulement, jamais « Retirer la photo »',
    (tester) async {
      server
        ..on(
          'GET',
          '/me',
          FakeResponse(200, {'data': userJson(role: 'cuisinier')}),
        )
        ..on(
          'PATCH',
          '/menu-items/1/availability',
          FakeResponse(200, {
            'data': menuItemJson(disponible: false, imageUrl: photoUrl),
          }),
        );
      await openMenu(tester);

      expect(find.text('Disponibilité des plats'), findsOneWidget);
      // Toucher le plat illustré change sa disponibilité : aucun formulaire.
      await tap(tester, find.text('Poulet braisé'));
      expect(
        server.requestsTo('PATCH', '/menu-items/1/availability'),
        hasLength(1),
      );
      expect(find.text('Modifier le plat'), findsNothing);
      expect(find.text('Retirer la photo'), findsNothing);
      expect(server.requestsTo('DELETE', '/menu-items/1/image'), isEmpty);
    },
  );

  testWidgets('avatars à initiales : comptes, formulaire, Mon compte', (
    tester,
  ) async {
    await pumpApp(tester);
    await tap(tester, tab('Comptes'));

    expect(find.text('NK'), findsOneWidget);
    expect(find.text('AT'), findsOneWidget);

    await tap(tester, find.text('Neema Kahindo'));
    expect(find.text('NK'), findsNWidgets(2));
    await tap(tester, find.text('Annuler'));

    await tap(tester, find.byTooltip('Mon compte'));
    expect(
      find.descendant(of: find.byType(BottomSheet), matching: find.text('AT')),
      findsOneWidget,
    );
  });
}
