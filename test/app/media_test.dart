import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/theme/app_theme.dart';
import 'package:furaha_restaurant/app/theme/brand_colors.dart';
import 'package:furaha_restaurant/app/widgets/media/network_photo.dart';
import 'package:furaha_restaurant/app/widgets/media/user_avatar.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/media/photo_picker.dart';
import 'package:furaha_restaurant/features/menu/data/menu_repository.dart';
import 'package:furaha_restaurant/features/menu/domain/menu.dart';
import 'package:furaha_restaurant/features/menu/presentation/widgets/menu_images.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';

/// Un faux fichier de [size] octets qui commence par [head].
Uint8List fileStartingWith(List<int> head, [int size = 64]) =>
    Uint8List(size)..setAll(0, head);

const jpegHead = [0xFF, 0xD8, 0xFF, 0xE0];

// Les composants d'image : formats, règles de l'API, initiales, décodage.
void main() {
  group('photos choisies sur le téléphone', () {
    test('format reconnu d’après le contenu, pas le nom', () {
      expect(PhotoFormat.detect(fileStartingWith(jpegHead)), PhotoFormat.jpeg);
      expect(PhotoFormat.detect(onePixelPng), PhotoFormat.png);
      expect(
        PhotoFormat.detect(
          fileStartingWith([
            ...'RIFF'.codeUnits,
            0,
            0,
            0,
            0,
            ...'WEBP'.codeUnits,
          ]),
        ),
        PhotoFormat.webp,
      );
      expect(PhotoFormat.detect(fileStartingWith('GIF89a'.codeUnits)), isNull);
      expect(PhotoFormat.detect(Uint8List(2)), isNull);
    });

    test('règles de l’API : JPG, PNG ou WebP, 2 Mo au plus', () {
      expect(MenuPhotoRules.problemWith(PickedPhoto(onePixelPng)), isNull);
      expect(
        MenuPhotoRules.problemWith(
          PickedPhoto(fileStartingWith('GIF89a'.codeUnits)),
        ),
        contains('JPG, PNG ou WebP'),
      );
      final limit = PickedPhoto(
        fileStartingWith(jpegHead, MenuPhotoRules.maxBytes),
      );
      expect(MenuPhotoRules.problemWith(limit), isNull);
      final heavy = PickedPhoto(
        fileStartingWith(jpegHead, MenuPhotoRules.maxBytes + 1),
      );
      expect(MenuPhotoRules.problemWith(heavy), contains('pèse 2,1${nbsp}Mo'));
    });

    test('taille d’un fichier, arrondie au-dessus', () {
      expect(formatFileSize(1), '1${nbsp}Ko');
      expect(formatFileSize(850 * 1024), '850${nbsp}Ko');
      expect(formatFileSize(2 * 1024 * 1024), '2,0${nbsp}Mo');
      expect(formatFileSize(2 * 1024 * 1024 + 1), '2,1${nbsp}Mo');
    });

    test('champs texte de l’envoi multipart', () {
      const input = MenuItemInput(
        categoryId: 3,
        nom: 'Sambusa',
        priceInCents: 1250,
        disponible: true,
      );
      expect(input.toFormFields(), {
        'category_id': '3',
        'nom': 'Sambusa',
        'description': '',
        'prix': '12.50',
        'disponible': '1',
      });
      const water = MenuItemInput(
        categoryId: 1,
        nom: 'Eau',
        description: 'Plate',
        priceInCents: 5,
        disponible: false,
      );
      expect(water.toFormFields(), containsPair('prix', '0.05'));
      expect(water.toFormFields(), containsPair('disponible', '0'));
      expect(water.toFormFields(), containsPair('description', 'Plate'));
    });
  });

  group('affichage', () {
    test('initiales des avatars', () {
      expect(UserAvatar.initialsOf('Neema Kahindo'), 'NK');
      expect(UserAvatar.initialsOf('  josué  '), 'J');
      expect(UserAvatar.initialsOf('Élodie Mbuyi Kabila'), 'ÉK');
      expect(UserAvatar.initialsOf('   '), '?');
    });

    test('photos décodées à la taille affichée', () {
      // Miniature de 56 px sur un écran 3x : assez large pour une photo 3:2.
      expect(NetworkPhoto.decodeWidth(const Size(56, 56), 3), 252);
      expect(NetworkPhoto.decodeWidth(const Size(200, 100), 2), 400);
      expect(
        NetworkPhoto.decodeWidth(const Size(double.infinity, 100), 2),
        isNull,
      );
    });

    test('image d’une catégorie : la photo de son premier plat illustré', () {
      final items = [
        MenuItem.fromJson(menuItemJson(id: 1)),
        MenuItem.fromJson(
          menuItemJson(id: 2, imageUrl: 'http://api.test/storage/menu/b.jpg'),
        ),
        MenuItem.fromJson(
          menuItemJson(
            id: 3,
            categoryId: 2,
            imageUrl: 'http://api.test/storage/menu/c.jpg',
          ),
        ),
      ];
      expect(
        CategoryCover.urlFor(const Category(id: 1, nom: 'Plats'), items),
        'http://api.test/storage/menu/b.jpg',
      );
      expect(
        CategoryCover.urlFor(const Category(id: 2, nom: 'Boissons'), items),
        'http://api.test/storage/menu/c.jpg',
      );
      expect(
        CategoryCover.urlFor(const Category(id: 9, nom: 'Desserts'), items),
        isNull,
      );
    });

    testWidgets('plat sans photo : l’emplacement, en clair comme en sombre', (
      tester,
    ) async {
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Center(
              child: DishThumbnail(item: MenuItem.fromJson(menuItemJson())),
            ),
          ),
        );
        expect(find.byIcon(dishPlaceholderIcon), findsOneWidget);
        expect(find.byType(Image), findsNothing);
        expect(tester.getSize(find.byType(DishThumbnail)), const Size(56, 56));
      }
    });

    testWidgets('avatar : initiales sur une couleur de la charte', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Center(child: UserAvatar(name: 'Neema Kahindo', seed: 3)),
        ),
      );
      expect(find.text('NK'), findsOneWidget);
      // Graine 3 : le couple bleu / blanc.
      expect(
        tester.widget<Text>(find.text('NK')).style?.color,
        BrandColors.white,
      );
      expect(tester.getSize(find.byType(UserAvatar)), const Size(40, 40));
    });
  });
}
