import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/core/pdf/pdf_tools.dart';
import 'package:material_ui/material_ui.dart';

/// Affiche un PDF de l'API (reçu, rapport de caisse) avec les boutons
/// « Imprimer » et « Partager ».
class PdfViewerScreen extends ConsumerStatefulWidget {
  const PdfViewerScreen({
    super.key,
    required this.title,
    required this.filename,
    required this.document,
  });

  final String title;

  /// Nom du fichier partagé, par exemple `recu-commande-42.pdf`.
  final String filename;

  /// Le provider qui télécharge le PDF.
  final FutureProvider<Uint8List> document;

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
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Imprimer',
            icon: const Icon(Icons.print_outlined),
            onPressed: bytes == null
                ? null
                : () => unawaited(
                    _run(() => tools.printDocument(bytes, name: widget.title)),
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
      body: AsyncValueView(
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
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outlineVariant,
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
