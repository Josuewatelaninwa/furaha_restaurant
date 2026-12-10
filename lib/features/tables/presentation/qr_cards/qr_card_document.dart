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
    required this.heading,
    required this.regular,
    required this.semiBold,
    required this.logoSvg,
  });

  /// Fraunces semi-gras : titres et grands chiffres.
  final pw.Font heading;

  /// Manrope normal et semi-gras : le reste du texte.
  final pw.Font regular;
  final pw.Font semiBold;

  /// Le logo horizontal officiel, en version mono-noir (règle de la marque
  /// pour les PDF et l'impression), tel qu'il est dans son fichier SVG.
  final String logoSvg;

  /// Lit les polices et le logo dans [bundle] (les ressources de l'app).
  static Future<QrCardResources> load(AssetBundle bundle) async {
    Future<pw.Font> font(String path) async =>
        pw.Font.ttf(await bundle.load(path));
    return QrCardResources(
      heading: await font(BrandAssets.fontHeading),
      regular: await font(BrandAssets.fontRegular),
      semiBold: await font(BrandAssets.fontSemiBold),
      logoSvg: await bundle.loadString(
        BrandAssets.horizontal(background: Brightness.light, mono: true),
      ),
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
    bold: resources.semiBold,
  );
  if (printable.isEmpty) {
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: theme,
        build: (_) => pw.Center(
          child: pw.Text(
            'Aucune table à imprimer pour le moment.',
            style: pw.TextStyle(font: resources.semiBold, fontSize: 14),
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
              decoration: pw.BoxDecoration(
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

// Les couleurs de la marque (lib/app/theme/brand_colors.dart), sur papier
// blanc : le doré foncé pour les cadres, les pastilles et le petit texte
// doré (le doré vif #F59E0B est réservé aux fonds sombres), le rouge pour
// le bandeau du slogan. Les gris sont du noir éclairci, comme dans le thème.
final _gold = _pdf(BrandColors.goldDark);
final _red = _pdf(BrandColors.red);
final _ink = _pdf(BrandColors.black);
final _white = _pdf(BrandColors.white);
final _secondary = _pdf(
  Color.alphaBlend(
    BrandColors.black.withValues(alpha: 0.74),
    BrandColors.white,
  ),
);
final _cutLine = _pdf(
  Color.alphaBlend(
    BrandColors.black.withValues(alpha: 0.40),
    BrandColors.white,
  ),
);

/// La carte d'une table.
class _QrCard {
  const _QrCard({required this.resources, this.wifi});

  final QrCardResources resources;
  final GuestWifi? wifi;

  pw.TextStyle get _kicker => pw.TextStyle(
    font: resources.semiBold,
    fontSize: 8.5,
    letterSpacing: 1.6,
    color: _gold,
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
          pw.Container(height: 1.2, color: _gold),
          pw.SizedBox(height: 3.5 * _mm),
          pw.Center(child: pw.Text('VOTRE TABLE', style: _kicker)),
          pw.Center(
            child: pw.Text(
              '${table.numero}',
              style: pw.TextStyle(
                font: resources.heading,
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
              style: _text(resources.semiBold, 8, _secondary),
            ),
          ),
          pw.SizedBox(height: 4 * _mm),
          pw.Text(
            'Commandez depuis votre téléphone',
            style: _text(resources.heading, 12),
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
            style: _text(resources.regular, 7.5, _secondary),
          ),
          pw.SizedBox(height: 2.5 * _mm),
          _footer(),
        ],
      ),
    );
  }

  /// Le logo horizontal (il porte déjà le nom du restaurant) et
  /// « Commande à table ». 46 mm de large : au-dessus du minimum de 35 mm
  /// imprimés ; la zone de protection est comprise dans le fichier SVG.
  pw.Widget _header() => pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.center,
    children: [
      pw.SvgImage(
        svg: resources.logoSvg,
        width: 46 * _mm,
        height: 46 * _mm * 192 / 563.35,
      ),
      pw.Spacer(),
      pw.Text('COMMANDE À TABLE', style: _kicker),
    ],
  );

  /// Le QR code, noir sur blanc, dans un cadre doré aux coins arrondis.
  /// La marge blanche autour du code aide les téléphones à le lire.
  pw.Widget _qrCode(String url) => pw.Center(
    child: pw.Container(
      width: 52 * _mm,
      height: 52 * _mm,
      padding: const pw.EdgeInsets.all(4 * _mm),
      decoration: pw.BoxDecoration(
        color: _white,
        border: pw.Border.all(color: _gold, width: 2),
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

  /// Une étape : son numéro en blanc dans une pastille dorée (5,9:1), puis
  /// le texte.
  pw.Widget _step(int number, String text) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 1.6 * _mm),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(
          width: 5 * _mm,
          height: 5 * _mm,
          alignment: pw.Alignment.center,
          decoration: pw.BoxDecoration(color: _gold, shape: pw.BoxShape.circle),
          child: pw.Text(
            '$number',
            style: _text(resources.semiBold, 8, _white),
          ),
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

  /// L'encadré à bordure dorée : appeler un serveur, demander l'addition.
  pw.Widget _helpBox() => pw.Container(
    padding: const pw.EdgeInsets.all(2.5 * _mm),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _gold),
      borderRadius: pw.BorderRadius.circular(2.5 * _mm),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('Besoin de nous$nbsp?', style: _text(resources.heading, 9.5)),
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
        style: _text(resources.semiBold, 9, _white),
      ),
    ),
  );
}
