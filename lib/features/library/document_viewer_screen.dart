import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../app/app_state.dart';
import '../../core/database/medical_cards_seed.dart';
import '../../core/models/document_item.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/empty_state_view.dart';

/// Visor local para PDF (`pdfrx`), EPUB (por capítulos), TXT y guías esenciales.
class DocumentViewerScreen extends StatefulWidget {
  const DocumentViewerScreen({
    super.key,
    required this.documentId,
    this.initialPageOrSection = 1,
    this.highlightQuery = '',
  });

  final int documentId;
  final int initialPageOrSection;
  final String highlightQuery;

  @override
  State<DocumentViewerScreen> createState() => _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends State<DocumentViewerScreen> {
  final PdfViewerController _pdfController = PdfViewerController();
  late final PdfTextSearcher _pdfSearcher = PdfTextSearcher(_pdfController);
  final ScrollController _sectionScrollController = ScrollController();

  bool _showPdfSearchBar = false;
  final TextEditingController _pdfSearchController = TextEditingController();
  bool _markedOpened = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_markedOpened) {
      _markedOpened = true;
      AppStateScope.of(context).markDocumentOpened(
        widget.documentId,
        lastPosition: widget.initialPageOrSection.toString(),
      );
    }
  }

  @override
  void dispose() {
    _pdfSearcher.dispose();
    _pdfSearchController.dispose();
    _sectionScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final doc = appState.getDocumentById(widget.documentId);

    if (doc == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Documento')),
        body: const EmptyStateView(
          icon: Icons.description_outlined,
          title: 'Documento no encontrado',
          description: 'Es posible que haya sido eliminado de la biblioteca.',
        ),
      );
    }

    if (doc.format == DocumentFormat.pdf) {
      return _buildPdfViewer(context, doc, appState);
    }
    final medicalCard = findMedicalCardByFilePath(doc.filePath);
    if (medicalCard != null) {
      return _buildMedicalCardViewer(context, doc, medicalCard, appState);
    }
    return _buildSectionedViewer(context, doc, appState);
  }

  Widget _buildMedicalCardViewer(
    BuildContext context,
    DocumentItem doc,
    MedicalQuickCard card,
    AppState appState,
  ) {
    final theme = Theme.of(context);
    final fontSize = 15.0 * appState.readerFontScale;
    final priorityColor = switch (card.priority) {
      MedicalCardPriority.critical => AppTheme.emergencyRed,
      MedicalCardPriority.urgent => AppTheme.signalAmber,
      MedicalCardPriority.environmental => const Color(0xFF4A90A4),
      MedicalCardPriority.protocol => AppTheme.forestGreen,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(
          card.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Reducir texto',
            icon: const Icon(Icons.text_decrease),
            onPressed: () =>
                appState.setReaderFontScale(appState.readerFontScale - 0.1),
          ),
          IconButton(
            tooltip: 'Aumentar texto',
            icon: const Icon(Icons.text_increase),
            onPressed: () =>
                appState.setReaderFontScale(appState.readerFontScale + 0.1),
          ),
          IconButton(
            tooltip: doc.isFavorite
                ? 'Quitar de favoritos'
                : 'Añadir a favoritos',
            icon: Icon(doc.isFavorite ? Icons.star : Icons.star_border),
            onPressed: () => appState.toggleFavorite(doc),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: priorityColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: priorityColor),
                ),
                child: Text(
                  card.priority.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: priorityColor,
                  ),
                ),
              ),
              Text(
                'TARJETA DE ACCIÓN RÁPIDA',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            card.summary,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),

          // Señales de alarma
          _TacticalCardBlock(
            title: 'SEÑALES DE ALARMA',
            icon: Icons.warning_amber_outlined,
            accentColor: AppTheme.signalAmber,
            items: card.warningSigns,
            fontSize: fontSize,
          ),
          const SizedBox(height: 12),

          // Pasos de actuación
          _TacticalCardBlock(
            title: 'PASOS DE ACTUACIÓN',
            icon: Icons.checklist_outlined,
            accentColor: AppTheme.forestGreen,
            items: card.steps,
            fontSize: fontSize,
            bullet: '',
          ),
          const SizedBox(height: 12),

          // Qué NO hacer
          _TacticalCardBlock(
            title: 'QUÉ NO HACER',
            icon: Icons.block_outlined,
            accentColor: AppTheme.emergencyRed,
            items: card.doNot,
            fontSize: fontSize,
            tintedBackground: true,
          ),
          const SizedBox(height: 12),

          // Notas de campo
          _TacticalCardBlock(
            title: 'NOTAS DE CAMPO',
            icon: Icons.info_outline,
            accentColor: theme.colorScheme.secondary,
            items: card.fieldNotes,
            fontSize: fontSize,
          ),
          const SizedBox(height: 12),
          Text(
            card.sourceRef,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPdfViewer(
    BuildContext context,
    DocumentItem doc,
    AppState appState,
  ) {
    final file = File(doc.filePath);
    if (!file.existsSync()) {
      return Scaffold(
        appBar: AppBar(title: Text(doc.title)),
        body: const EmptyStateView(
          icon: Icons.broken_image_outlined,
          title: 'Archivo PDF no disponible',
          description:
              'No se encontró el archivo físico en el almacenamiento local.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          doc.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: <Widget>[
          IconButton(
            tooltip: doc.isFavorite
                ? 'Quitar de favoritos'
                : 'Añadir a favoritos',
            icon: Icon(doc.isFavorite ? Icons.star : Icons.star_border),
            onPressed: () => appState.toggleFavorite(doc),
          ),
          IconButton(
            tooltip: 'Buscar dentro del PDF',
            icon: const Icon(Icons.search),
            onPressed: () => setState(
              () => _showPdfSearchBar = !_showPdfSearchBar,
            ),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (doc.needsOcr)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.signalAmber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppTheme.signalAmber),
                ),
                child: const Text(
                  'Este PDF no tiene capa de texto suficiente (parece escaneado). '
                  'Puedes leer sus páginas, pero necesita OCR previo para aparecer '
                  'en el buscador global.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
          if (_showPdfSearchBar)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _pdfSearchController,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (value) {
                        _pdfSearcher.startTextSearch(value);
                      },
                      decoration: const InputDecoration(
                        hintText: 'Buscar en este PDF…',
                        isDense: true,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Anterior',
                    icon: const Icon(Icons.keyboard_arrow_up),
                    onPressed: _pdfSearcher.goToPrevMatch,
                  ),
                  IconButton(
                    tooltip: 'Siguiente',
                    icon: const Icon(Icons.keyboard_arrow_down),
                    onPressed: _pdfSearcher.goToNextMatch,
                  ),
                ],
              ),
            ),
          Expanded(
            child: PdfViewer.file(
              doc.filePath,
              controller: _pdfController,
              initialPageNumber: widget.initialPageOrSection,
              params: PdfViewerParams(
                pagePaintCallbacks: <PdfViewerPagePaintCallback>[
                  _pdfSearcher.pageTextMatchPaintCallback,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionedViewer(
    BuildContext context,
    DocumentItem doc,
    AppState appState,
  ) {
    final theme = Theme.of(context);
    final chunks = appState.getChunksForDocument(doc.id);
    final fontSize = 15.0 * appState.readerFontScale;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          doc.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Reducir texto',
            icon: const Icon(Icons.text_decrease),
            onPressed: () =>
                appState.setReaderFontScale(appState.readerFontScale - 0.1),
          ),
          IconButton(
            tooltip: 'Aumentar texto',
            icon: const Icon(Icons.text_increase),
            onPressed: () =>
                appState.setReaderFontScale(appState.readerFontScale + 0.1),
          ),
          IconButton(
            tooltip: doc.isFavorite
                ? 'Quitar de favoritos'
                : 'Añadir a favoritos',
            icon: Icon(doc.isFavorite ? Icons.star : Icons.star_border),
            onPressed: () => appState.toggleFavorite(doc),
          ),
        ],
      ),
      body: chunks.isEmpty
          ? const EmptyStateView(
              icon: Icons.article_outlined,
              title: 'Sin contenido indexado',
              description:
                  'Este documento no contiene texto legible indexado todavía.',
            )
          : ListView.builder(
              controller: _sectionScrollController,
              padding: const EdgeInsets.all(14),
              itemCount: chunks.length,
              itemBuilder: (context, index) {
                final chunk = chunks[index];
                final isHighlightedSection =
                    chunk.pageOrSection == widget.initialPageOrSection &&
                        widget.initialPageOrSection > 1;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isHighlightedSection
                          ? theme.colorScheme.primaryContainer
                              .withValues(alpha: 0.35)
                          : theme.cardTheme.color,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isHighlightedSection
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          chunk.sectionTitle.isNotEmpty
                              ? chunk.sectionTitle
                              : 'Sección ${chunk.pageOrSection}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          chunk.content,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: fontSize,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _TacticalCardBlock extends StatelessWidget {
  const _TacticalCardBlock({
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.items,
    required this.fontSize,
    this.bullet = '• ',
    this.tintedBackground = false,
  });

  final String title;
  final IconData icon;
  final Color accentColor;
  final List<String> items;
  final double fontSize;
  final String bullet;
  final bool tintedBackground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tintedBackground
            ? accentColor.withValues(alpha: 0.12)
            : theme.cardTheme.color,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: accentColor.withValues(alpha: tintedBackground ? 0.75 : 0.45),
          width: 1.1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 18, color: accentColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: SelectableText(
                '$bullet$item',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: fontSize,
                  height: 1.45,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
