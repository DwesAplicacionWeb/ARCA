import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/storage/document_storage_service.dart';
import '../../core/zim/kiwix_opds_service.dart';
import '../../shared/widgets/empty_state_view.dart';

/// Explorador del catálogo oficial en español de Kiwix (`library.kiwix.org`).
class KiwixCatalogScreen extends StatefulWidget {
  const KiwixCatalogScreen({super.key});

  @override
  State<KiwixCatalogScreen> createState() => _KiwixCatalogScreenState();
}

class _KiwixCatalogScreenState extends State<KiwixCatalogScreen> {
  final KiwixOpdsService _opds = const KiwixOpdsService();
  final TextEditingController _searchCtrl = TextEditingController();

  List<KiwixCatalogEntry> _entries = const <KiwixCatalogEntry>[];
  bool _loading = false;
  String? _error;
  String _selectedQuery = 'wikipedia';

  String? _activeDownloadId;
  bool _cancelRequested = false;
  int _downloadedBytes = 0;
  int _totalBytes = 0;

  static const List<({String label, String query})> _quickFilters =
      <({String label, String query})>[
    (label: 'Wikipedia', query: 'wikipedia'),
    (label: 'Medicina', query: 'medicine'),
    (label: 'Wikilibros', query: 'wikibooks'),
    (label: 'Geografía', query: 'geography'),
    (label: 'Historia', query: 'history'),
    (label: 'Matemáticas', query: 'mathematics'),
    (label: 'Todo (ES)', query: ''),
  ];

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = _selectedQuery;
    _loadCatalog();
  }

  @override
  void dispose() {
    _cancelRequested = true;
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _opds.fetchSpanishEntries(
        query: _searchCtrl.text.trim(),
        count: 40,
      );
      if (!mounted) return;
      setState(() {
        _entries = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'No se pudo conectar con library.kiwix.org. Comprueba tu conexión a Internet.\n$e';
      });
    }
  }

  Future<void> _downloadAndRegister(KiwixCatalogEntry entry) async {
    if (_activeDownloadId != null) return;
    final appState = AppStateScope.of(context);

    setState(() {
      _activeDownloadId = entry.id;
      _cancelRequested = false;
      _downloadedBytes = 0;
      _totalBytes = entry.sizeBytes;
    });

    try {
      final file = await _opds.downloadZimEntry(
        entry: entry,
        storageMetrics: appState.storageMetrics,
        isCancelled: () => _cancelRequested,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _downloadedBytes = received;
            _totalBytes = total;
          });
        },
      );
      if (!mounted) return;
      final registered = await appState.addZimArchiveFromPath(file.path);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Enciclopedia "${registered.title}" instalada y lista sin conexión.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _activeDownloadId = null;
          _cancelRequested = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Catálogo Kiwix (ES)'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _loadCatalog,
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              controller: _searchCtrl,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _loadCatalog(),
              decoration: InputDecoration(
                hintText: 'Filtrar en español (ej. medicina, wikibooks)…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'Buscar',
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: _loadCatalog,
                ),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: _quickFilters
                  .map(
                    (f) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(f.label),
                        selected: _selectedQuery == f.query,
                        onSelected: (_) {
                          setState(() {
                            _selectedQuery = f.query;
                            _searchCtrl.text = f.query;
                          });
                          _loadCatalog();
                        },
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          if (_loading) const LinearProgressIndicator(),
          const Divider(height: 1),
          Expanded(
            child: _error != null
                ? EmptyStateView(
                    icon: Icons.cloud_off_outlined,
                    title: 'Sin conexión al catálogo',
                    description: _error!,
                    actionLabel: 'Reintentar',
                    onAction: _loadCatalog,
                  )
                : _entries.isEmpty && !_loading
                    ? const EmptyStateView(
                        icon: Icons.search_off,
                        title: 'Sin resultados',
                        description:
                            'No se encontraron archivos ZIM en español con ese filtro.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _entries.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final entry = _entries[index];
                          final isActive = _activeDownloadId == entry.id;
                          final progress = _totalBytes > 0
                              ? (_downloadedBytes / _totalBytes).clamp(0.0, 1.0)
                              : null;

                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    entry.title,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (entry.summary.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 4),
                                    Text(
                                      entry.summary,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: <Widget>[
                                      Text(
                                        DocumentStorageService.formatBytes(
                                          entry.sizeBytes,
                                        ),
                                        style: theme.textTheme.labelSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '${entry.articleCount} artículos',
                                        style: theme.textTheme.labelSmall,
                                      ),
                                      if (entry.flavour.isNotEmpty)
                                        Text(
                                          'Variante: ${entry.flavour}',
                                          style: theme.textTheme.labelSmall,
                                        ),
                                      if (entry.updatedDate.isNotEmpty)
                                        Text(
                                          entry.updatedDate,
                                          style: theme.textTheme.labelSmall,
                                        ),
                                    ],
                                  ),
                                  if (isActive) ...<Widget>[
                                    const SizedBox(height: 10),
                                    LinearProgressIndicator(value: progress),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${DocumentStorageService.formatBytes(_downloadedBytes)}'
                                      '${_totalBytes > 0 ? ' / ${DocumentStorageService.formatBytes(_totalBytes)}' : ''}',
                                      style: theme.textTheme.labelSmall,
                                    ),
                                  ],
                                  const SizedBox(height: 10),
                                  if (isActive)
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        setState(() => _cancelRequested = true);
                                      },
                                      icon: const Icon(Icons.pause, size: 18),
                                      label: const Text('Pausar'),
                                    )
                                  else
                                    FilledButton.icon(
                                      onPressed: _activeDownloadId != null
                                          ? null
                                          : () => _downloadAndRegister(entry),
                                      icon: const Icon(Icons.download, size: 18),
                                      label: const Text('Descargar e instalar'),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
