import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:furaha_restaurant/app/theme/brand_assets.dart';
import 'package:furaha_restaurant/app/theme/brand_colors.dart';
import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/features/tables/domain/guest_wifi.dart';
import 'package:furaha_restaurant/features/tables/domain/restaurant_table.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

// Les cartes QR à poser sur les tables, fabriquées dans l'app avec le
// paquet pdf : deux cartes A5 (148 × 210 mm) par feuille A4 paysage,
// séparées par un trait de découpe.
//
// Chaque carte guide le client pas à pas : le numéro de sa table, le QR
// code, comment commander, comment appeler un serveur ou demander
// l'addition. Les textes reprennent les mots de la page que le client voit
// en scannant (restaurant-api, resources/views/qr/table.blade.php) :
// « Envoyer la commande », « Vos commandes », « Appeler un serveur »,
// « Demander l'addition ».

/// Les polices et le logo des cartes, lus dans les ressources de l'app.
class QrCardResources {
  const QrCardResources({
    required this.light,
    required this.regular,
    required this.medium,
    required this.bold,
    required this.logo,
  });

  final pw.Font light;
  final pw.Font regular;
  final pw.Font medium;
  final pw.Font bold;
  final pw.ImageProvider logo;

  /// Lit Poppins et le logo dans [bundle] (les ressources de l'app).
  static Future<QrCardResources> load(AssetBundle bundle) async {
    Future<pw.Font> font(String path) async =>
        pw.Font.ttf(await bundle.load(path));
    final logo = await bundle.load(BrandAssets.logo);
    return QrCardResources(
      light: await font(BrandAssets.fontLight),
      regular: await font(BrandAssets.fontRegular),
      medium: await font(BrandAssets.fontMedium),
      bold: await font(BrandAssets.fontBold),
      logo: pw.MemoryImage(logo.buffer.asUint8List()),
    );
  }
}

/// Les étapes imprimées sur la carte de la table [numero] ; avec [wifi],
/// la connexion au Wi-Fi des clients vient en premier.
List<String> qrCardSteps(int numero, {GuestWifi? wifi}) => [
  if (wifi != null && !wifi.isEmpty)
    wifi.password.trim().isEmpty
        ? 'Connectez-vous au Wi-Fi ${quoted(wifi.name.trim())}.'
        : 'Connectez-vous au Wi-Fi ${quoted(wifi.name.trim())} '
              '(mot de passe$nbsp: ${wifi.password.trim()}).',
  'Ouvrez l’appareil photo de votre téléphone et visez le code.',
  'Touchez le lien qui s’affiche$nbsp: la page de la table $numero '
      's’ouvre, avec le menu.',
  'Indiquez la quantité de chaque plat choisi, puis touchez '
      '${quoted('Envoyer la commande')}.',
  'Un serveur confirme votre commande, puis la cuisine la prépare. '
      'Suivez-la dans ${quoted('Vos commandes')}.',
];

/// Les tables qui peuvent avoir une carte : celles dont l'API donne le
/// lien du QR code, rangées par numéro.
List<RestaurantTable> printableTables(Iterable<RestaurantTable> tables) => [
  for (final table in tables)
    if (table.qrUrl case final url? when url.isNotEmpty) table,
]..sort((a, b) => a.numero.compareTo(b.numero));

/// Fabrique le PDF des cartes de [tables] ; sans table imprimable, une
/// page le dit.
///
/// [compress] : `false` laisse le texte du PDF lisible, pour les tests.
Future<Uint8List> buildQrCardsPdf({
  required List<RestaurantTable> tables,
  required QrCardResources resources,
  GuestWifi? wifi,
  bool compress = true,
}) {
  final printable = printableTables(tables);
  final document = pw.Document(
    title: printable.length == 1
        ? 'Carte QR de la table ${printable.single.numero}'
        : 'Cartes QR des tables',
    author: BrandTexts.appName,
    creator: BrandTexts.appName,
    compress: compress,
  );
  final theme = pw.ThemeData.withFont(
    base: resources.regular,
    bold: resources.bold,
  );
  if (printable.isEmpty) {
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: theme,
        build: (_) => pw.Center(
          child: pw.Text(
            'Aucune table à imprimer pour le moment.',
            style: pw.TextStyle(font: resources.medium, fontSize: 14),
          ),
        ),
      ),
    );
    return document.save();
  }
  final card = _QrCard(resources: resources, wifi: wifi);
  for (var i = 0; i < printable.length; i += 2) {
    final pair = printable.sublist(i, math.min(i + 2, printable.length));
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: pw.EdgeInsets.zero,
        theme: theme,
        build: (_) => pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Expanded(child: card.build(pair.first)),
            // Le trait de découpe, au milieu de la feuille.
            pw.Container(
              width: 0,
              margin: const pw.EdgeInsets.symmetric(vertical: 6 * _mm),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  left: pw.BorderSide(
                    color: _cutLine,
                    width: 0.8,
                    style: pw.BorderStyle.dashed,
                  ),
                ),
              ),
            ),
            pw.Expanded(
              child: pair.length > 1 ? card.build(pair.last) : pw.SizedBox(),
            ),
          ],
        ),
      ),
    );
  }
  return document.save();
}

/// Un millimètre, en points PDF.
const _mm = PdfPageFormat.mm;

PdfColor _pdf(Color color) => PdfColor.fromInt(color.toARGB32());

// Les couleurs de la charte (lib/app/theme/brand_colors.dart), sur papier
// blanc : l'orange foncé pour le petit texte (contraste suffisant), l'orange
// vif pour les cadres et les pastilles.
final _orange = _pdf(BrandColors.orange);
final _orangeText = _pdf(BrandColors.orangeText);
final _red = _pdf(BrandColors.red);
final _ink = _pdf(BrandColors.ink);
final _secondary = _pdf(BrandColors.secondaryTextLight);
const _cutLine = PdfColors.grey500;

/// La carte d'une table.
class _QrCard {
  const _QrCard({required this.resources, this.wifi});

  final QrCardResources resources;
  final GuestWifi? wifi;

  pw.TextStyle get _kicker => pw.TextStyle(
    font: resources.medium,
    fontSize: 8.5,
    letterSpacing: 1.6,
    color: _orangeText,
  );

  pw.TextStyle _text(pw.Font font, double size, [PdfColor? color]) =>
      pw.TextStyle(font: font, fontSize: size, color: color ?? _ink);

  pw.Widget build(RestaurantTable table) {
    final steps = qrCardSteps(table.numero, wifi: wifi);
    return pw.Padding(
      padding: const pw.EdgeInsets.fromLTRB(
        12 * _mm,
        10 * _mm,
        12 * _mm,
        9 * _mm,
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _header(),
          pw.SizedBox(height: 3 * _mm),
          pw.Container(height: 1.2, color: _orange),
          pw.SizedBox(height: 3.5 * _mm),
          pw.Center(child: pw.Text('VOTRE TABLE', style: _kicker)),
          pw.Center(
            child: pw.Text(
              '${table.numero}',
              style: pw.TextStyle(
                font: resources.bold,
                fontSize: 38,
                color: _ink,
                height: 1,
              ),
            ),
          ),
          pw.SizedBox(height: 2.5 * _mm),
          _qrCode(table.qrUrl!),
          pw.SizedBox(height: 1.5 * _mm),
          pw.Center(
            child: pw.Text(
              'Scannez-moi avec l’appareil photo de votre téléphone',
              style: _text(resources.medium, 8, _secondary),
            ),
          ),
          pw.SizedBox(height: 4 * _mm),
          pw.Text(
            'Commandez depuis votre téléphone',
            style: _text(resources.bold, 12),
          ),
          pw.SizedBox(height: 2 * _mm),
          for (final (index, step) in steps.indexed) _step(index + 1, step),
          pw.SizedBox(height: 1.5 * _mm),
          _helpBox(),
          pw.Spacer(),
          pw.Text(
            'Le code ne s’ouvre pas$nbsp? Un membre de l’équipe prend votre '
            'commande à table.',
            textAlign: pw.TextAlign.center,
            style: _text(resources.light, 7.5, _secondary),
          ),
          pw.SizedBox(height: 2.5 * _mm),
          _footer(),
        ],
      ),
    );
  }

  /// Le logo, le nom du restaurant et « Commande à table ».
  pw.Widget _header() => pw.Row(
    children: [
      pw.Image(resources.logo, width: 12 * _mm, height: 12 * _mm),
      pw.SizedBox(width: 3 * _mm),
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(BrandTexts.appName, style: _text(resources.bold, 15)),
            pw.Text('COMMANDE À TABLE', style: _kicker),
          ],
        ),
      ),
    ],
  );

  /// Le QR code, noir sur blanc, dans un cadre orange aux coins arrondis.
  /// La marge blanche autour du code aide les téléphones à le lire.
  pw.Widget _qrCode(String url) => pw.Center(
    child: pw.Container(
      width: 52 * _mm,
      height: 52 * _mm,
      padding: const pw.EdgeInsets.all(4 * _mm),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: _orange, width: 2),
        borderRadius: pw.BorderRadius.circular(4 * _mm),
      ),
      child: pw.BarcodeWidget(
        barcode: pw.Barcode.qrCode(
          errorCorrectLevel: pw.BarcodeQRCorrectionLevel.medium,
        ),
        data: url,
        drawText: false,
      ),
    ),
  );

  /// Une étape : son numéro dans une pastille orange, puis le texte.
  pw.Widget _step(int number, String text) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 1.6 * _mm),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(
          width: 5 * _mm,
          height: 5 * _mm,
          alignment: pw.Alignment.center,
          decoration: pw.BoxDecoration(
            color: _orange,
            shape: pw.BoxShape.circle,
          ),
          child: pw.Text('$number', style: _text(resources.bold, 8)),
        ),
        pw.SizedBox(width: 2.5 * _mm),
        pw.Expanded(
          child: pw.Padding(
            padding: const pw.EdgeInsets.only(top: 0.4 * _mm),
            child: pw.Text(text, style: _text(resources.regular, 8.5)),
          ),
        ),
      ],
    ),
  );

  /// L'encadré à bordure orange : appeler un serveur, demander l'addition.
  pw.Widget _helpBox() => pw.Container(
    padding: const pw.EdgeInsets.all(2.5 * _mm),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _orange),
      borderRadius: pw.BorderRadius.circular(2.5 * _mm),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('Besoin de nous$nbsp?', style: _text(resources.bold, 9.5)),
        pw.SizedBox(height: 0.8 * _mm),
        pw.Text(
          'En haut de la même page, touchez ${quoted('Appeler un serveur')}'
          '$nbsp: quelqu’un vient à votre table. Pour régler, touchez '
          '${quoted('Demander l’addition')}.',
          style: _text(resources.regular, 8.5),
        ),
      ],
    ),
  );

  /// Le bandeau rouge et le slogan, en blanc.
  pw.Widget _footer() => pw.Container(
    padding: const pw.EdgeInsets.symmetric(vertical: 2.5 * _mm),
    decoration: pw.BoxDecoration(
      color: _red,
      borderRadius: pw.BorderRadius.circular(2 * _mm),
    ),
    child: pw.Center(
      child: pw.Text(
        BrandTexts.slogan,
        style: _text(resources.medium, 9, PdfColors.white),
      ),
    ),
  );
}
