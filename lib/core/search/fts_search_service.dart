import '../database/app_database.dart';
import '../models/search_result.dart';
import 'search_engine.dart';

/// Proveedor de búsqueda sobre SQLite FTS5 (`unicode61 remove_diacritics 2`).
class FtsSearchService implements SearchProvider {
  FtsSearchService(this._database);

  final AppDatabase _database;

  @override
  String get id => 'sqlite_fts5';

  /// Convierte la entrada libre del usuario en una consulta FTS5 segura.
  ///
  /// - Conserva frases exactas entre comillas dobles (`"agua potable"`).
  /// - Neutraliza operadores especiales de FTS5 que podrían lanzar errores.
  /// - Admite búsqueda por palabras sueltas insensible a mayúsculas y tildes.
  static String buildFtsQuery(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return '';

    final tokens = <String>[];
    final pattern = RegExp(r'"([^"]+)"|(\S+)');

    for (final match in pattern.allMatches(trimmed)) {
      final phrase = match.group(1);
      final word = match.group(2);

      if (phrase != null) {
        final cleanedPhrase = _cleanPhrase(phrase);
        if (cleanedPhrase.isNotEmpty) {
          tokens.add('"$cleanedPhrase"');
        }
      } else if (word != null) {
        final cleanedParts = _extractSafeTerms(word);
        for (final part in cleanedParts) {
          tokens.add('"$part"*');
        }
      }
    }

    return tokens.join(' ');
  }

  static String _cleanPhrase(String input) {
    return input
        .replaceAll('"', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static List<String> _extractSafeTerms(String token) {
    final cleaned = token
        .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
        .trim();
    if (cleaned.isEmpty) return const <String>[];
    return cleaned.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  }

  @override
  Future<List<SearchResult>> search(
    String query, {
    String? categoryFilter,
    int limit = 40,
  }) async {
    return searchSync(query, categoryFilter: categoryFilter, limit: limit);
  }

  List<SearchResult> searchSync(
    String query, {
    String? categoryFilter,
    int limit = 40,
  }) {
    final ftsQuery = buildFtsQuery(query);
    if (ftsQuery.isEmpty) return const <SearchResult>[];

    final hasCategory =
        categoryFilter != null && categoryFilter.trim().isNotEmpty;
    final args = <Object?>[ftsQuery];
    final categoryClause = hasCategory ? 'AND f.category = ?' : '';
    if (hasCategory) {
      args.add(categoryFilter.trim());
    }
    args.add(limit);

    final rows = _database.rawDb.select(
      '''
      SELECT
        f.title,
        f.section_title,
        f.category,
        f.document_id,
        f.page_or_section,
        f.source_type,
        d.format,
        snippet(document_chunks_fts, 2, '[[', ']]', '…', 18) AS matched_snippet,
        bm25(document_chunks_fts, 3.0, 2.0, 1.0) AS rank_score
      FROM document_chunks_fts f
      INNER JOIN documents d ON d.id = CAST(f.document_id AS INTEGER)
      WHERE document_chunks_fts MATCH ?
      $categoryClause
      ORDER BY rank_score ASC
      LIMIT ?;
      ''',
      args,
    );

    final results = <SearchResult>[];
    for (final row in rows) {
      final docId = int.tryParse(row['document_id']?.toString() ?? '');
      final pageOrSection =
          int.tryParse(row['page_or_section']?.toString() ?? '') ?? 1;
      final category = (row['category'] as String?) ?? '';
      final sourceType = (row['source_type'] as String?) ?? 'user';
      final bm25Value = (row['rank_score'] as num?)?.toDouble() ?? 0.0;

      results.add(
        SearchResult(
          sourceId: id,
          sourceKind: SearchSourceKind.fromDocumentMeta(sourceType, category),
          documentId: docId,
          title: (row['title'] as String?) ?? 'Documento',
          sectionTitle: (row['section_title'] as String?) ?? '',
          category: category,
          format: (row['format'] as String?) ?? 'txt',
          snippet: (row['matched_snippet'] as String?) ?? '',
          pageOrSection: pageOrSection,
          // FTS5 bm25() devuelve valores negativos (más negativo = mejor relevancia).
          rawScore: -bm25Value,
        ),
      );
    }

    return results;
  }
}
