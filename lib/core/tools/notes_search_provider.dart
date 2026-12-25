import '../database/app_database.dart';
import '../models/search_result.dart';
import '../search/fts_search_service.dart';
import '../search/search_engine.dart';

/// Proveedor FTS5 para que las notas locales aparezcan en el buscador global.
class NotesSearchProvider implements SearchProvider {
  NotesSearchProvider(this._database);

  final AppDatabase _database;

  @override
  String get id => 'notes_fts5';

  @override
  Future<List<SearchResult>> search(
    String query, {
    String? categoryFilter,
    int limit = 20,
  }) async {
    final ftsQuery = FtsSearchService.buildFtsQuery(query);
    if (ftsQuery.isEmpty) return const <SearchResult>[];

    final hasCategory =
        categoryFilter != null && categoryFilter.trim().isNotEmpty;
    final args = <Object?>[ftsQuery];
    final catClause = hasCategory ? 'AND category = ?' : '';
    if (hasCategory) {
      args.add(categoryFilter.trim());
    }
    args.add(limit);

    final rows = _database.rawDb.select(
      '''
      SELECT
        note_id,
        title,
        category,
        snippet(notes_fts, 1, '[[', ']]', '…', 16) AS matched_snippet,
        bm25(notes_fts, 2.5, 1.0) AS rank_score
      FROM notes_fts
      WHERE notes_fts MATCH ?
      $catClause
      ORDER BY rank_score ASC
      LIMIT ?;
      ''',
      args,
    );

    return rows.map((row) {
      final noteId = int.tryParse(row['note_id']?.toString() ?? '');
      final bm25 = (row['rank_score'] as num?)?.toDouble() ?? 0.0;
      return SearchResult(
        sourceId: id,
        sourceKind: SearchSourceKind.notes,
        documentId: noteId,
        title: (row['title'] as String?) ?? 'Nota',
        sectionTitle: 'Nota local',
        category: (row['category'] as String?) ?? 'General',
        format: 'nota',
        snippet: (row['matched_snippet'] as String?) ?? '',
        pageOrSection: 1,
        rawScore: -bm25,
        externalRef: noteId != null ? 'note|$noteId' : null,
      );
    }).toList();
  }
}
