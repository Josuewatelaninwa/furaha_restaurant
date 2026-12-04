import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

/// Afficher, imprimer et partager un PDF, avec le paquet printing.
///
/// On n'utilise que ses fonctions « système » (rendu des pages en images,
/// fenêtre d'impression, partage) : l'affichage est fait par nos propres
/// widgets, avec le thème de l'app. Les tests remplacent cette classe.
class PdfTools {
  const PdfTools();

  /// Les pages du PDF en images PNG.
  Future<List<Uint8List>> rasterize(Uint8List document) async => [
    await for (final page in Printing.raster(document, dpi: 144))
      await page.toPng(),
  ];

  /// Ouvre la fenêtre d'impression du téléphone (imprimante, ou
  /// « Enregistrer au format PDF »).
  Future<void> printDocument(Uint8List document, {required String name}) =>
      Printing.layoutPdf(onLayout: (_) async => document, name: name);

  /// Partage le PDF (WhatsApp, e-mail…).
  Future<void> share(Uint8List document, {required String filename}) =>
      Printing.sharePdf(bytes: document, filename: filename);
}

final pdfToolsProvider = Provider<PdfTools>((ref) => const PdfTools());
