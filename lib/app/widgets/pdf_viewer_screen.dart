import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/theme/brand_colors.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/core/pdf/pdf_tools.dart';
import 'package:material_ui/material_ui.dart';

/// Affiche un PDF (ticket de caisse, facture, rapport de caisse, cartes QR)
/// avec les boutons « Imprimer » et « Partager ».
class PdfViewerScreen extends ConsumerStatefulWidget {
  const PdfViewerScreen({
    super.key,
    required this.title,
    this.subtitle,
    required this.filename,
    required this.document,
    this.actions = const [],
    this.notice,
  });

  final String title;

  /// Une seconde ligne, plus petite, sous le titre (par exemple
  /// « Commande n° 42 ») : le titre reste court sur un petit téléphone.
  final String? subtitle;

  /// Le nom du document à l'impression : « Facture – Commande n° 42 ».
  String get documentName => subtitle == null ? title : '$title – $subtitle';

  /// Nom du fichier partagé, par exemple `facture-commande-42.pdf`.
  final String filename;

  /// Le provider qui télécharge (ou fabrique) le PDF.
  final FutureProvider<Uint8List> document;

  /// Des boutons en plus dans la barre, avant « Imprimer » et « Partager ».
  final List<Widget> actions;

  /// Un message au-dessus des pages (un avertissement, par exemple). Il
  /// peut ne rien afficher.
  final Widget? notice;

  @override
  ConsumerState<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends ConsumerState<PdfViewerScreen> {
  Uint8List? _renderedBytes;
  Future<List<Uint8List>>? _pages;

  /// Les pages en images, calculées une seule fois par document.
  Future<List<Uint8List>> _pagesOf(Uint8List bytes) {
    if (!identical(bytes, _renderedBytes) || _pages == null) {
      _renderedBytes = bytes;
      _pages = ref.read(pdfToolsProvider).rasterize(bytes);
    }
    return _pages!;
  }

  @override
  Widget build(BuildContext context) {
    final document = ref.watch(widget.document);
    final bytes = document.value;
    final tools = ref.watch(pdfToolsProvider);
    return Scaffold(
      appBar: AppBar(
        title: switch (widget.subtitle) {
          null => Text(widget.title),
          final subtitle => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.title),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        },
        actions: [
          ...widget.actions,
          IconButton(
            tooltip: 'Imprimer',
            icon: const Icon(Icons.print_outlined),
            onPressed: bytes == null
                ? null
                : () => unawaited(
                    _run(
                      () =>
                          tools.printDocument(bytes, name: widget.documentName),
                    ),
                  ),
          ),
          IconButton(
            tooltip: 'Partager',
            icon: const Icon(Icons.share_outlined),
            onPressed: bytes == null
                ? null
                : () => unawaited(
                    _run(() => tools.share(bytes, filename: widget.filename)),
                  ),
          ),
        ],
      ),
      body: _withNotice(
        AsyncValueView(
          value: document,
          onRetry: () => ref.invalidate(widget.document),
          data: (bytes) => FutureBuilder<List<Uint8List>>(
            future: _pagesOf(bytes),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(
                  child: MessageView(
                    icon: Icons.picture_as_pdf_outlined,
                    message:
                        'Impossible d’afficher le document ici. Utilisez '
                        '« Imprimer » ou « Partager ».',
                  ),
                );
              }
              final pages = snapshot.data;
              if (pages == null) {
                return const Center(child: CircularProgressIndicator());
              }
              return InteractiveViewer(
                maxScale: 4,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final (index, page) in pages.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        // Une feuille blanche sous chaque page : le paquet
                        // printing rend les pages sur un fond transparent,
                        // et les PDF ne peignent pas leur fond. Sans elle, le
                        // texte noir serait illisible en mode sombre.
                        // L'impression et le partage ne passent pas par ici.
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: BrandColors.white,
                            border: Border.all(
                              color: Theme.of(context)
                                  .colorScheme
                                  .outlineVariant,
                            ),
                          ),
                          child: Image.memory(
                            page,
                            semanticLabel: 'Page ${index + 1}',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _withNotice(Widget pages) {
    final notice = widget.notice;
    if (notice == null) {
      return pages;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        notice,
        Expanded(child: pages),
      ],
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on Exception {
      if (mounted) {
        showMessage(context, 'Action impossible sur cet appareil.');
      }
    }
  }
}
