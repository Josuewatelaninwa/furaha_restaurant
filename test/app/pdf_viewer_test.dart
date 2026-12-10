import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/theme/app_theme.dart';
import 'package:furaha_restaurant/app/theme/brand_colors.dart';
import 'package:furaha_restaurant/app/widgets/pdf_viewer_screen.dart';
import 'package:furaha_restaurant/core/pdf/pdf_tools.dart';
import 'package:furaha_restaurant/core/riverpod_retry.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';

/// Un faux document : les faux outils PDF en font une page (une image).
final _document = FutureProvider<Uint8List>((ref) async => fakePdf);

void main() {
  testWidgets('mode sombre : chaque page du PDF est posée sur une feuille '
      'blanche', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: noAutomaticRetry,
        overrides: [pdfToolsProvider.overrideWithValue(FakePdfTools())],
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeMode.dark,
          home: PdfViewerScreen(
            title: 'Reçu',
            filename: 'recu.pdf',
            document: _document,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final page = find.bySemanticsLabel('Page 1');
    expect(page, findsOneWidget);
    // L'écran est bien en thème sombre (fond noir)…
    final theme = Theme.of(tester.element(find.byType(PdfViewerScreen)));
    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, BrandColors.black);
    // … mais la page repose sur du blanc : son cadre le plus proche.
    final sheet = tester.widget<DecoratedBox>(
      find
          .ancestor(of: find.byType(Image), matching: find.byType(DecoratedBox))
          .first,
    );
    expect((sheet.decoration as BoxDecoration).color, BrandColors.white);
  });
}
