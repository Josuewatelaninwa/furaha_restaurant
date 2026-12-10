import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/theme/app_theme.dart';
import 'package:furaha_restaurant/app/theme/brand_assets.dart';
import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Le fichier SVG affiché par l'unique SvgPicture de l'écran.
String shownAsset(WidgetTester tester) {
  final picture = tester.widget<SvgPicture>(find.byType(SvgPicture));
  return (picture.bytesLoader as SvgAssetLoader).assetName;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('chaque logo de BrandAssets est bien embarqué dans l’app', () async {
    const logos = [
      BrandAssets.horizontalColorOnDark,
      BrandAssets.horizontalColorOnLight,
      BrandAssets.horizontalMonoWhite,
      BrandAssets.horizontalMonoBlack,
      BrandAssets.compactColorOnDark,
      BrandAssets.compactColorOnLight,
      BrandAssets.compactMonoWhite,
      BrandAssets.compactMonoBlack,
      BrandAssets.symbolColorOnDark,
      BrandAssets.symbolColorOnLight,
      BrandAssets.symbolMonoWhite,
      BrandAssets.symbolMonoBlack,
    ];
    for (final path in logos) {
      expect(await rootBundle.loadString(path), startsWith('<svg'));
    }
  });

  test('seuls les 12 SVG de la marque sont embarqués, aucun PNG', () async {
    // Le manifeste liste tout ce que pubspec.yaml fait entrer dans l’app.
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final brand = manifest
        .listAssets()
        .where((path) => path.startsWith('assets/brand/'))
        .toList();
    expect(brand, hasLength(12));
    expect(brand.where((path) => !path.endsWith('.svg')), isEmpty);
  });

  test('la version suit le fond, jamais l’inverse', () {
    expect(
      BrandAssets.compact(background: Brightness.dark),
      BrandAssets.compactColorOnDark,
    );
    expect(
      BrandAssets.compact(background: Brightness.light),
      BrandAssets.compactColorOnLight,
    );
    expect(
      BrandAssets.horizontal(background: Brightness.light, mono: true),
      BrandAssets.horizontalMonoBlack,
    );
    expect(
      BrandAssets.symbol(background: Brightness.dark, mono: true),
      BrandAssets.symbolMonoWhite,
    );
  });

  testWidgets('BrandLogo : version du thème, proportions et nom annoncé', (
    tester,
  ) async {
    Future<void> show(ThemeData theme, Widget logo) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Center(child: logo),
        ),
      );
      // Le changement de thème est animé : on attend sa fin.
      await tester.pumpAndSettle();
    }

    await show(AppTheme.dark, const BrandLogo.compact(width: 120));
    expect(shownAsset(tester), BrandAssets.compactColorOnDark);
    expect(find.bySemanticsLabel('Furaha Restaurant'), findsOneWidget);
    // Jamais déformé : la hauteur suit le rapport du fichier (272,6 × 281,4).
    expect(
      tester.getSize(find.byType(SvgPicture)).height,
      closeTo(120 * 281.4 / 272.6, 0.01),
    );

    await show(AppTheme.light, const BrandLogo.horizontal());
    expect(shownAsset(tester), BrandAssets.horizontalColorOnLight);

    // Symbole seul : sa zone de protection (1/4 de sa taille) l'entoure.
    await show(AppTheme.light, const BrandLogo.symbol(size: 48));
    expect(shownAsset(tester), BrandAssets.symbolColorOnLight);
    expect(tester.getSize(find.byType(BrandLogo)), const Size(72, 72));
  });
}
