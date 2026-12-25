import '../database/app_database.dart';
import '../models/search_result.dart';
import '../search/search_engine.dart';
import 'zim_service.dart';

/// Proveedor federado que consulta los archivos `.zim` instalados en paralelo
/// al índice FTS5, sin duplicar millones de artículos en SQLite.
class ZimSearchProvider implements SearchProvider {
  ZimSearchProvider({
    required this.database,
    ZimService? zimService,
  }) : zimService = zimService ?? const ZimService();

  final AppDatabase database;
  final ZimService zimService;

  @override
  String get id => 'libkiwix_zim';

  @override
  Future<List<SearchResult>> search(
    String query, {
    String? categoryFilter,
    int limit = 20,
  }) async {
    // Si el usuario filtró explícitamente por otra categoría concreta que no es Enciclopedia,
    // omitir ZIM para respetar el filtro.
    if (categoryFilter != null &&
        categoryFilter.trim().isNotEmpty &&
        categoryFilter.trim().toLowerCase() != 'enciclopedia') {
      return const <SearchResult>[];
    }

    final archives = database.listZimArchives();
    if (archives.isEmpty) return const <SearchResult>[];

    final perArchiveLimit = (limit / archives.length).ceil().clamp(3, limit);
    final results = <SearchResult>[];

    for (final archive in archives) {
      final hits = await zimService.searchInArchive(
        archive: archive,
        query: query,
        limit: perArchiveLimit,
      );
      for (final hit in hits) {
        results.add(
          SearchResult(
            sourceId: id,
            sourceKind: SearchSourceKind.zim,
            documentId: null,
            title: hit.title,
            sectionTitle: hit.archiveTitle,
            category: 'Enciclopedia',
            format: 'zim',
            snippet: hit.snippet,
            pageOrSection: 1,
            rawScore: hit.score,
            externalRef: '${archive.id}|${hit.path}',
          ),
        );
      }
    }

    return results.take(limit).toList();
  }
}
