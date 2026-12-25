import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/models/collection_item.dart';
import '../../core/models/document_item.dart';
import '../../core/storage/document_storage_service.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/empty_state_view.dart';

/// Biblioteca personal: importación SAF, colecciones, favoritos y gestión local.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final TextEditingController _filterController = TextEditingController();
  bool _favoritesOnly = false;
  String? _selectedCategory;
  int? _selectedCollectionId;
  bool _includeEssential = false;

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  Future<void> _importDocument() async {
    final appState = AppStateScope.of(context);
    final selectedCategory = await _askCategoryDialog(
      title: 'Categoría del documento',
      initialCategory: DocumentCategories.general,
    );
    if (selectedCategory == null || !mounted) return;

    final picked = await FilePicker.pickFile(
      dialogTitle: 'Seleccionar PDF, EPUB o TXT',
      type: FileType.custom,
      allowedExtensions: const <String>['pdf', 'epub', 'txt'],
    );
    if (picked == null || picked.path == null || !mounted) return;

    final outcome = await appState.importDocumentFromPath(
      sourcePath: picked.path!,
      originalFilename: picked.name,
      category: selectedCategory,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(outcome.message)),
    );
  }

  Future<String?> _askCategoryDialog({
    required String title,
    required String initialCategory,
  }) async {
    var current = initialCategory;
    return showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: RadioGroup<String>(
              groupValue: current,
              onChanged: (value) {
                if (value != null) {
                  setDialogState(() => current = value);
                }
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: DocumentCategories.all
                    .map(
                      (cat) => RadioListTile<String>(
                        value: cat,
                        dense: true,
                        title: Text(cat),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, current),
              child: const Text('Continuar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createCollectionDialog() async {
    final controller = TextEditingController();
    final appState = AppStateScope.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nueva colección'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nombre de la colección',
            hintText: 'Ej.: Manuales de radio, Botiquín…',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Crear'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty || !mounted) return;
    try {
      appState.createCollection(name);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo crear la colección: $e')),
      );
    }
  }

  Future<void> _renameDocumentDialog(DocumentItem doc) async {
    final controller = TextEditingController(text: doc.title);
    final appState = AppStateScope.of(context);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Renombrar documento'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nombre visible'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newTitle == null || newTitle.isEmpty) return;
    appState.renameDocument(doc.id, newTitle);
  }

  Future<void> _assignCollectionsDialog(DocumentItem doc) async {
    final appState = AppStateScope.of(context);
    final collections = appState.listCollections();
    if (collections.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Primero crea una colección con el botón +.'),
        ),
      );
      return;
    }

    final selected = Set<int>.from(appState.getCollectionIdsForDocument(doc.id));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Colecciones'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: collections
                  .map(
                    (col) => CheckboxListTile(
                      value: selected.contains(col.id),
                      title: Text(col.name),
                      onChanged: (checked) {
                        setDialogState(() {
                          if (checked ?? false) {
                            selected.add(col.id);
                          } else {
                            selected.remove(col.id);
                          }
                        });
                      },
                    ),
                  )
                  .toList(),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (confirmed ?? false) {
      appState.setDocumentCollections(doc.id, selected);
    }
  }

  Future<void> _confirmDelete(DocumentItem doc) async {
    final appState = AppStateScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar documento'),
        content: Text(
          'Se eliminará "${doc.title}", su copia local y su índice de búsqueda.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.emergencyRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await appState.deleteDocument(doc);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appState = AppStateScope.of(context);
    final collections = appState.listCollections();
    final documents = appState.listDocuments(
      category: _selectedCategory,
      sourceType: _includeEssential ? null : 'user',
      favoritesOnly: _favoritesOnly,
      collectionId: _selectedCollectionId,
      query: _filterController.text,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Biblioteca'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Nueva colección',
            icon: const Icon(Icons.create_new_folder_outlined),
            onPressed: _createCollectionDialog,
          ),
          IconButton(
            tooltip: 'Buscar en todo',
            icon: const Icon(Icons.search),
            onPressed: () => context.push('/buscar'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: appState.isBusy ? null : _importDocument,
        icon: const Icon(Icons.file_upload_outlined),
        label: const Text('Importar'),
      ),
      body: Column(
        children: <Widget>[
          if (appState.isBusy)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              color: theme.colorScheme.primaryContainer,
              child: Row(
                children: <Widget>[
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      appState.busyMessage,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: TextField(
              controller: _filterController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Filtrar por título…',
                prefixIcon: const Icon(Icons.filter_list),
                suffixIcon: _filterController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _filterController.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
          ),

          // Filtros rápidos: favoritos, guías esenciales y colecciones
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: const Text('Favoritos'),
                    selected: _favoritesOnly,
                    onSelected: (v) => setState(() => _favoritesOnly = v),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: const Text('Incluir guías'),
                    selected: _includeEssential,
                    onSelected: (v) => setState(() => _includeEssential = v),
                  ),
                ),
                ...collections.map(
                  (CollectionItem col) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text('${col.name} (${col.documentCount})'),
                      selected: _selectedCollectionId == col.id,
                      onSelected: (v) => setState(
                        () => _selectedCollectionId = v ? col.id : null,
                      ),
                    ),
                  ),
                ),
                ...DocumentCategories.all.map(
                  (cat) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(cat),
                      selected: _selectedCategory == cat,
                      onSelected: (v) => setState(
                        () => _selectedCategory = v ? cat : null,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: documents.isEmpty
                ? EmptyStateView(
                    icon: Icons.library_books_outlined,
                    title: 'Tu biblioteca está vacía',
                    description:
                        'Importa documentos PDF, EPUB o TXT desde memoria interna, '
                        'microSD o USB OTG. Se indexarán localmente para aparecer en '
                        'el buscador global sin conexión.',
                    actionLabel: 'Importar documento',
                    onAction: _importDocument,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                    itemCount: documents.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final doc = documents[index];
                      return _DocumentCard(
                        document: doc,
                        onOpen: () => context.push('/documento/${doc.id}'),
                        onToggleFavorite: () => appState.toggleFavorite(doc),
                        onRename: () => _renameDocumentDialog(doc),
                        onAssignCollections: () => _assignCollectionsDialog(doc),
                        onChangeCategory: () async {
                          final newCat = await _askCategoryDialog(
                            title: 'Cambiar categoría',
                            initialCategory: doc.category,
                          );
                          if (newCat != null) {
                            appState.updateDocumentCategory(doc.id, newCat);
                          }
                        },
                        onDelete: doc.isEssential
                            ? null
                            : () => _confirmDelete(doc),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    required this.document,
    required this.onOpen,
    required this.onToggleFavorite,
    required this.onRename,
    required this.onAssignCollections,
    required this.onChangeCategory,
    this.onDelete,
  });

  final DocumentItem document;
  final VoidCallback onOpen;
  final VoidCallback onToggleFavorite;
  final VoidCallback onRename;
  final VoidCallback onAssignCollections;
  final VoidCallback onChangeCategory;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sizeText = DocumentStorageService.formatBytes(document.fileSize);
    final pageUnit = document.format == DocumentFormat.pdf ? 'pág.' : 'sec.';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                _iconForFormat(document.format),
                color: theme.colorScheme.primary,
                size: 28,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      document.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${document.format.label} · ${document.category} · $sizeText · ${document.pageCount} $pageUnit',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (document.needsOcr) ...<Widget>[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF4DE),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: const Color(0xFFE0B25A)),
                        ),
                        child: const Text(
                          'Necesita OCR para búsqueda de texto',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF5C3B00),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IconButton(
                    tooltip: document.isFavorite
                        ? 'Quitar de favoritos'
                        : 'Añadir a favoritos',
                    icon: Icon(
                      document.isFavorite ? Icons.star : Icons.star_border,
                      color: document.isFavorite
                          ? const Color(0xFFB8860B)
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    onPressed: onToggleFavorite,
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Más opciones',
                    onSelected: (value) {
                      switch (value) {
                        case 'rename':
                          onRename();
                        case 'category':
                          onChangeCategory();
                        case 'collections':
                          onAssignCollections();
                        case 'delete':
                          onDelete?.call();
                      }
                    },
                    itemBuilder: (context) => <PopupMenuEntry<String>>[
                      const PopupMenuItem<String>(
                        value: 'rename',
                        child: Text('Renombrar'),
                      ),
                      const PopupMenuItem<String>(
                        value: 'category',
                        child: Text('Cambiar categoría'),
                      ),
                      const PopupMenuItem<String>(
                        value: 'collections',
                        child: Text('Colecciones'),
                      ),
                      if (onDelete != null)
                        const PopupMenuItem<String>(
                          value: 'delete',
                          child: Text('Eliminar'),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconForFormat(DocumentFormat format) {
    return switch (format) {
      DocumentFormat.pdf => Icons.picture_as_pdf_outlined,
      DocumentFormat.epub => Icons.book_outlined,
      DocumentFormat.txt => Icons.article_outlined,
      DocumentFormat.guide => Icons.verified_outlined,
    };
  }
}
