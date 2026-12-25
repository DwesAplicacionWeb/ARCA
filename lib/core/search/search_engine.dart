import '../models/search_result.dart';

/// Interfaz común para cada motor de búsqueda local (FTS5 hoy, ZIM en Fase 3).
abstract interface class SearchProvider {
  String get id;

  Future<List<SearchResult>> search(
    String query, {
    String? categoryFilter,
    int limit = 30,
  });
}

/// Orquestador del buscador global offline con ponderación anti-monopolio.
class GlobalSearchEngine {
  GlobalSearchEngine({
    required this.providers,
    this.maxZimRatio = 0.35,
    this.maxResultsPerDocument = 3,
  });

  final List<SearchProvider> providers;

  /// Cuota máxima de resultados procedentes de Wikipedia/ZIM en la vista global.
  final double maxZimRatio;

  /// Máximo de fragmentos mostrados de un mismo documento para que libros
  /// extensos (p. ej. manuales de 800 páginas) no saturen la búsqueda global.
  final int maxResultsPerDocument;

  Future<List<SearchResult>> search(
    String query, {
    String? categoryFilter,
    SearchSourceKind? sourceFilter,
    int limit = 40,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <SearchResult>[];

    final allWeighted = <SearchResult>[];

    final providerResults = await Future.wait(
      providers.map(
        (provider) => provider.search(
          trimmed,
          categoryFilter: categoryFilter,
          limit: limit,
        ),
      ),
    );

    for (final rawList in providerResults) {
      if (rawList.isEmpty) continue;

      final maxScore = rawList
          .map((r) => r.rawScore)
          .fold<double>(0.0, (a, b) => b > a ? b : a);
      final minScore = rawList
          .map((r) => r.rawScore)
          .fold<double>(maxScore, (a, b) => b < a ? b : a);
      final spread = maxScore - minScore;

      for (final item in rawList) {
        if (sourceFilter != null && item.sourceKind != sourceFilter) {
          continue;
        }
        final normalized = spread > 0.0001
            ? ((item.rawScore - minScore) / spread).clamp(0.0, 1.0)
            : 1.0;
        final weighted = normalized * item.sourceKind.rankingWeight;
        allWeighted.add(
          item.copyWith(
            normalizedScore: normalized,
            finalScore: weighted,
          ),
        );
      }
    }

    allWeighted.sort((a, b) => b.finalScore.compareTo(a.finalScore));

    final capped = _applyPerDocumentCap(allWeighted);

    // Si el usuario filtró explícitamente por Wikipedia, no aplicar cuota ZIM.
    if (sourceFilter == SearchSourceKind.zim) {
      return capped.take(limit).toList();
    }

    return _applyAntiMonopolyQuota(capped, limit);
  }

  /// Limita cuántas coincidencias puede aportar un mismo documento en la lista global.
  List<SearchResult> _applyPerDocumentCap(List<SearchResult> sorted) {
    if (maxResultsPerDocument <= 0) return sorted;
    final countsByDoc = <int, int>{};
    final result = <SearchResult>[];

    for (final item in sorted) {
      final docId = item.documentId;
      if (docId == null) {
        result.add(item);
        continue;
      }
      final current = countsByDoc[docId] ?? 0;
      if (current < maxResultsPerDocument) {
        countsByDoc[docId] = current + 1;
        result.add(item);
      }
    }
    return result;
  }

  /// Evita que Wikipedia/ZIM monopolice los primeros resultados cuando hay otras fuentes.
  List<SearchResult> _applyAntiMonopolyQuota(
    List<SearchResult> sorted,
    int limit,
  ) {
    final maxZim = (limit * maxZimRatio).floor().clamp(1, limit);
    final selected = <SearchResult>[];
    final deferredZim = <SearchResult>[];
    var zimCount = 0;

    for (final item in sorted) {
      if (item.sourceKind == SearchSourceKind.zim) {
        if (zimCount < maxZim) {
          selected.add(item);
          zimCount++;
        } else {
          deferredZim.add(item);
        }
      } else {
        selected.add(item);
      }
      if (selected.length >= limit) break;
    }

    // Si quedan huecos libres porque no hay suficientes documentos locales, rellenar con ZIM.
    if (selected.length < limit && deferredZim.isNotEmpty) {
      final remaining = limit - selected.length;
      selected.addAll(deferredZim.take(remaining));
    }

    return selected;
  }
}
