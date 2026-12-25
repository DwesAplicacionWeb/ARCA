import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/models/zim_models.dart';
import '../../core/storage/document_storage_service.dart';
import '../../shared/widgets/empty_state_view.dart';

/// Enciclopedia offline basada en `org.kiwix:libkiwix` (archivos `.zim` sin descomprimir).
class EncyclopediaScreen extends StatefulWidget {
  const EncyclopediaScreen({super.key});

  @override
  State<EncyclopediaScreen> createState() => _EncyclopediaScreenState();
}

class _EncyclopediaScreenState extends State<EncyclopediaScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<ZimSearchHit> _searchResults = const <ZimSearchHit>[];
  bool _isSearching = false;
  bool _isAdding = false;
  int _tabIndex = 0; // 0: Archivos, 1: Favoritos, 2: Historial

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _addZimFile() async {
    final appState = AppStateScope.of(context);
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Seleccionar archivo ZIM (ej. Wikipedia en español)',
      type: FileType.any,
    );
    if (picked == null || picked.path == null || !mounted) return;
    if (!picked.name.toLowerCase().endsWith('.zim')) {
      _showMessage('Selecciona un archivo con extensión .zim.');
      return;
    }

    setState(() => _isAdding = true);
    try {
      final archive = await appState.addZimArchiveFromPath(picked.path!);
      if (!mounted) return;
      _showMessage(
        'Enciclopedia "${archive.title}" añadida (${archive.articleCount} artículos).',
      );
    } catch (e) {
      if (!mounted) return;
      _showMessage('$e');
    } finally {
      if (mounted) {
        setState(() => _isAdding = false);
      }
    }
  }

  Future<void> _runSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() => _searchResults = const <ZimSearchHit>[]);
      return;
    }
    setState(() => _isSearching = true);
    try {
      final hits = await AppStateScope.of(context).searchZimArchives(trimmed);
      if (!mounted) return;
      setState(() {
        _searchResults = hits;
        _isSearching = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSearching = false);
      _showMessage('Error al buscar en ZIM: $e');
    }
  }

  Future<void> _openArticle(
    ZimArchiveItem archive,
    String path,
    String title,
  ) async {
    try {
      await AppStateScope.of(context).openZimArticle(
        archive: archive,
        entryPath: path,
        title: title,
      );
    } catch (e) {
      if (!mounted) return;
      _showMessage('$e');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final archives = appState.listZimArchives();
    final bookmarks = appState.listZimBookmarks();
    final history = appState.listZimHistory();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Enciclopedia offline'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Descargar de Kiwix (ES)',
            icon: const Icon(Icons.cloud_download_outlined),
            onPressed: () => context.push('/enciclopedia/catalogo'),
          ),
          IconButton(
            tooltip: 'Añadir archivo .zim',
            icon: const Icon(Icons.add),
            onPressed: _isAdding ? null : _addZimFile,
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (_isAdding || _isSearching) const LinearProgressIndicator(),
          if (archives.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onSubmitted: _runSearch,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Buscar en tus archivos ZIM…',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (_searchController.text.isNotEmpty)
                        IconButton(
                          tooltip: 'Limpiar',
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            _runSearch('');
                          },
                        ),
                      IconButton(
                        tooltip: 'Buscar',
                        icon: const Icon(Icons.arrow_forward),
                        onPressed: () => _runSearch(_searchController.text),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (archives.isNotEmpty && _searchResults.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Wrap(
                spacing: 8,
                children: <Widget>[
                  ChoiceChip(
                    label: Text('Archivos (${archives.length})'),
                    selected: _tabIndex == 0,
                    onSelected: (_) => setState(() => _tabIndex = 0),
                  ),
                  ChoiceChip(
                    label: Text('Favoritos (${bookmarks.length})'),
                    selected: _tabIndex == 1,
                    onSelected: (_) => setState(() => _tabIndex = 1),
                  ),
                  ChoiceChip(
                    label: Text('Historial (${history.length})'),
                    selected: _tabIndex == 2,
                    onSelected: (_) => setState(() => _tabIndex = 2),
                  ),
                ],
              ),
            ),
          const Divider(height: 1),
          Expanded(
            child: _searchResults.isNotEmpty
                ? _buildSearchResults(archives, appState)
                : archives.isEmpty
                    ? EmptyStateView(
                        icon: Icons.menu_book_outlined,
                        title: 'Sin archivos ZIM instalados',
                        description:
                            'Descarga archivos .zim filtrados en español directamente '
                            'desde el catálogo oficial de Kiwix (Wikipedia Medicina, '
                            'Wikilibros, Ciencia…) o añade un archivo .zim local.',
                        actionLabel: 'Descargar de Kiwix (ES)',
                        onAction: () => context.push('/enciclopedia/catalogo'),
                      )
                    : switch (_tabIndex) {
                        1 => _buildBookmarks(archives, bookmarks, appState),
                        2 => _buildHistory(archives, history, appState),
                        _ => _buildArchivesList(archives, appState),
                      },
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults(
    List<ZimArchiveItem> archives,
    AppState appState,
  ) {
    final byId = <String, ZimArchiveItem>{for (final a in archives) a.id: a};
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: _searchResults.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final hit = _searchResults[index];
        final archive = byId[hit.archiveId];
        return Card(
          child: ListTile(
            title: Text(
              hit.title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              hit.snippet.isNotEmpty ? hit.snippet : hit.archiveTitle,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              tooltip: 'Guardar favorito',
              icon: const Icon(Icons.bookmark_add_outlined),
              onPressed: () {
                appState.addZimBookmark(
                  archiveId: hit.archiveId,
                  entryPath: hit.path,
                  title: hit.title,
                );
                _showMessage('Guardado en favoritos de enciclopedia.');
              },
            ),
            onTap: archive == null
                ? null
                : () => _openArticle(archive, hit.path, hit.title),
          ),
        );
      },
    );
  }

  Widget _buildArchivesList(
    List<ZimArchiveItem> archives,
    AppState appState,
  ) {
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: archives.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final archive = archives[index];
        final sizeLabel = DocumentStorageService.formatBytes(archive.fileSize);
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  archive.title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                if (archive.description.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    archive.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: <Widget>[
                    Text('${archive.articleCount} artículos',
                        style: Theme.of(context).textTheme.labelSmall),
                    Text(sizeLabel,
                        style: Theme.of(context).textTheme.labelSmall),
                    if (archive.language.isNotEmpty)
                      Text('Idioma: ${archive.language}',
                          style: Theme.of(context).textTheme.labelSmall),
                    if (archive.date.isNotEmpty)
                      Text('Fecha: ${archive.date}',
                          style: Theme.of(context).textTheme.labelSmall),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: <Widget>[
                    FilledButton.icon(
                      onPressed: () => _openArticle(
                        archive,
                        archive.mainPath,
                        archive.title,
                      ),
                      icon: const Icon(Icons.menu_book, size: 18),
                      label: const Text('Abrir portada'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => appState.removeZimArchive(archive.id),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Quitar'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBookmarks(
    List<ZimArchiveItem> archives,
    List<ZimBookmarkItem> bookmarks,
    AppState appState,
  ) {
    if (bookmarks.isEmpty) {
      return const EmptyStateView(
        icon: Icons.bookmark_border,
        title: 'Sin favoritos',
        description: 'Guarda artículos útiles desde los resultados de búsqueda.',
      );
    }
    final byId = <String, ZimArchiveItem>{for (final a in archives) a.id: a};
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: bookmarks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final bm = bookmarks[index];
        final archive = byId[bm.archiveId];
        return Card(
          child: ListTile(
            leading: const Icon(Icons.bookmark),
            title: Text(bm.title),
            subtitle: Text(archive?.title ?? 'ZIM'),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () =>
                  appState.removeZimBookmark(bm.archiveId, bm.entryPath),
            ),
            onTap: archive == null
                ? null
                : () => _openArticle(archive, bm.entryPath, bm.title),
          ),
        );
      },
    );
  }

  Widget _buildHistory(
    List<ZimArchiveItem> archives,
    List<ZimHistoryItem> history,
    AppState appState,
  ) {
    if (history.isEmpty) {
      return const EmptyStateView(
        icon: Icons.history,
        title: 'Sin historial reciente',
        description: 'Aquí aparecerán los artículos ZIM que consultes.',
      );
    }
    final byId = <String, ZimArchiveItem>{for (final a in archives) a.id: a};
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: appState.clearZimHistory,
            icon: const Icon(Icons.delete_sweep_outlined, size: 18),
            label: const Text('Limpiar historial'),
          ),
        ),
        ...history.map(
          (item) {
            final archive = byId[item.archiveId];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  leading: const Icon(Icons.history),
                  title: Text(item.title),
                  subtitle: Text(archive?.title ?? 'ZIM'),
                  onTap: archive == null
                      ? null
                      : () => _openArticle(archive, item.entryPath, item.title),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
