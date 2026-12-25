import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/models/document_item.dart';
import '../../core/models/search_history_entry.dart';
import '../../core/models/search_result.dart';
import '../../shared/widgets/empty_state_view.dart';

/// Buscador global unificado sobre el índice FTS5 local (y ZIM en Fase 3).
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({
    super.key,
    this.initialQuery = '',
  });

  final String initialQuery;

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  late final TextEditingController _controller;
  String? _selectedCategory;
  List<SearchResult> _results = const <SearchResult>[];
  List<SearchHistoryEntry> _history = const <SearchHistoryEntry>[];
  bool _hasSearched = false;
  bool _isSearching = false;
  bool _initialized = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _reloadHistory();
      if (widget.initialQuery.trim().isNotEmpty) {
        _runSearch(widget.initialQuery.trim());
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _reloadHistory() {
    final appState = AppStateScope.of(context);
    setState(() {
      _history = appState.getSearchHistory();
    });
  }

  Future<void> _runSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _results = const <SearchResult>[];
        _hasSearched = false;
        _errorMessage = null;
      });
      return;
    }

    final appState = AppStateScope.of(context);
    setState(() {
      _isSearching = true;
      _errorMessage = null;
    });

    try {
      final results = await appState.searchGlobal(
        trimmed,
        categoryFilter: _selectedCategory,
      );
      if (!mounted) return;
      setState(() {
        _results = results;
        _hasSearched = true;
        _isSearching = false;
        _history = appState.getSearchHistory();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _hasSearched = true;
        _errorMessage = 'Error al ejecutar la búsqueda: $e';
      });
    }
  }

  Future<void> _openResult(SearchResult result) async {
    if (result.sourceKind == SearchSourceKind.zim) {
      final appState = AppStateScope.of(context);
      try {
        await appState.openZimSearchResult(result);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo abrir el artículo ZIM: $e')),
        );
      }
      return;
    }

    if (result.sourceKind == SearchSourceKind.notes) {
      context.push('/herramientas');
      return;
    }

    final docId = result.documentId;
    if (docId == null) return;
    final query = Uri.encodeQueryComponent(_controller.text.trim());
    context.push('/documento/$docId?page=${result.pageOrSection}&q=$query');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appState = AppStateScope.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Buscador global'),
        actions: <Widget>[
          if (_history.isNotEmpty)
            IconButton(
              tooltip: 'Borrar historial',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () {
                appState.clearSearchHistory();
                _reloadHistory();
              },
            ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: TextField(
              controller: _controller,
              autofocus: widget.initialQuery.isEmpty,
              textInputAction: TextInputAction.search,
              onSubmitted: _runSearch,
              decoration: InputDecoration(
                hintText: 'Palabras o "frase exacta" (sin tildes también funciona)',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (_controller.text.isNotEmpty)
                      IconButton(
                        tooltip: 'Limpiar',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _controller.clear();
                          _runSearch('');
                        },
                      ),
                    IconButton(
                      tooltip: 'Buscar',
                      icon: const Icon(Icons.arrow_forward),
                      onPressed: () => _runSearch(_controller.text),
                    ),
                  ],
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),

          // Filtros por categoría
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: const Text('Todos'),
                    selected: _selectedCategory == null,
                    onSelected: (_) {
                      setState(() => _selectedCategory = null);
                      if (_hasSearched) {
                        _runSearch(_controller.text);
                      }
                    },
                  ),
                ),
                ...DocumentCategories.all.map(
                  (category) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(category),
                      selected: _selectedCategory == category,
                      onSelected: (selected) {
                        setState(
                          () => _selectedCategory = selected ? category : null,
                        );
                        if (_hasSearched) {
                          _runSearch(_controller.text);
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: _isSearching
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                    ? EmptyStateView(
                        icon: Icons.error_outline,
                        title: 'No se pudo completar la búsqueda',
                        description: _errorMessage!,
                      )
                    : !_hasSearched
                        ? _buildHistoryView(theme)
                        : _results.isEmpty
                            ? EmptyStateView(
                                icon: Icons.search_off,
                                title: 'Sin coincidencias',
                                description:
                                    'No se encontraron resultados locales para '
                                    '"${_controller.text.trim()}".\n'
                                    'Prueba con menos palabras o cambia el filtro de categoría.',
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(12),
                                itemCount: _results.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (context, index) {
                                  final item = _results[index];
                                  return _SearchResultCard(
                                    result: item,
                                    onTap: () => _openResult(item),
                                  );
                                },
                              ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryView(ThemeData theme) {
    if (_history.isEmpty) {
      return const EmptyStateView(
        icon: Icons.manage_search,
        title: 'Busca en todos tus documentos',
        description:
            'Consulta guías esenciales y archivos PDF, EPUB o TXT importados.\n'
            'Usa comillas dobles para frases exactas, por ejemplo: "agua potable".\n'
            'La búsqueda ignora mayúsculas y tildes.',
      );
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Text(
          'Búsquedas recientes',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        ..._history.map(
          (entry) => ListTile(
            leading: const Icon(Icons.history),
            title: Text(entry.query),
            subtitle: entry.categoryFilter != null
                ? Text('Categoría: ${entry.categoryFilter}')
                : null,
            onTap: () {
              _controller.text = entry.query;
              setState(() => _selectedCategory = entry.categoryFilter);
              _runSearch(entry.query);
            },
          ),
        ),
      ],
    );
  }
}

class _SearchResultCard extends StatelessWidget {
  const _SearchResultCard({
    required this.result,
    required this.onTap,
  });

  final SearchResult result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locationLabel = result.format == 'pdf'
        ? 'Página ${result.pageOrSection}'
        : result.sectionTitle.isNotEmpty
            ? result.sectionTitle
            : 'Sección ${result.pageOrSection}';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  _TinyTag(
                    text: result.sourceKind.label,
                    color: theme.colorScheme.primaryContainer,
                    textColor: theme.colorScheme.onPrimaryContainer,
                  ),
                  _TinyTag(
                    text: result.category,
                    color: theme.colorScheme.surfaceContainerHighest,
                    textColor: theme.colorScheme.onSurfaceVariant,
                  ),
                  _TinyTag(
                    text: result.format.toUpperCase(),
                    color: theme.colorScheme.surfaceContainerHighest,
                    textColor: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                result.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                locationLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              if (result.snippet.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                _HighlightedSnippet(text: result.snippet),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TinyTag extends StatelessWidget {
  const _TinyTag({
    required this.text,
    required this.color,
    required this.textColor,
  });

  final String text;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: textColor,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _HighlightedSnippet extends StatelessWidget {
  const _HighlightedSnippet({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spans = <TextSpan>[];
    final regex = RegExp(r'\[\[(.*?)\]\]');
    var cursor = 0;

    for (final match in regex.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      spans.add(
        TextSpan(
          text: match.group(1),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            backgroundColor: theme.colorScheme.tertiaryContainer,
            color: theme.colorScheme.onTertiaryContainer,
          ),
        ),
      );
      cursor = match.end;
    }

    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }

    return RichText(
      maxLines: 4,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurface,
          height: 1.35,
        ),
        children: spans,
      ),
    );
  }
}
