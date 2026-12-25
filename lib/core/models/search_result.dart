/// Origen de un resultado del buscador global unificado.
enum SearchSourceKind {
  medicalCard('medical_card', 'Tarjeta rápida', 1.35),
  essential('essential', 'Guía esencial', 1.35),
  medical('medical', 'Medicina y primeros auxilios', 1.20),
  survival('survival', 'Supervivencia', 1.20),
  user('user', 'Biblioteca', 1.10),
  notes('notes', 'Notas', 1.05),
  zim('zim', 'Wikipedia', 0.80);

  const SearchSourceKind(this.id, this.label, this.rankingWeight);

  final String id;
  final String label;

  /// Multiplicador anti-monopolio aplicado a la puntuación normalizada `[0, 1]`.
  final double rankingWeight;

  static SearchSourceKind fromDocumentMeta(String sourceType, String category) {
    if (sourceType == 'medical_card') return SearchSourceKind.medicalCard;
    if (sourceType == 'essential') return SearchSourceKind.essential;
    if (category == 'Primeros auxilios') return SearchSourceKind.medical;
    if (category == 'Supervivencia' ||
        category == 'Agua potable' ||
        category == 'Refugios' ||
        category == 'Orientación' ||
        category == 'Seguridad básica' ||
        category == 'Protección civil') {
      return SearchSourceKind.survival;
    }
    if (sourceType == 'notes') return SearchSourceKind.notes;
    if (sourceType == 'zim') return SearchSourceKind.zim;
    return SearchSourceKind.user;
  }
}

/// Resultado unificado devuelto por el buscador global offline.
class SearchResult {
  const SearchResult({
    required this.sourceId,
    required this.sourceKind,
    required this.documentId,
    required this.title,
    required this.sectionTitle,
    required this.category,
    required this.format,
    required this.snippet,
    required this.pageOrSection,
    required this.rawScore,
    this.normalizedScore = 0.0,
    this.finalScore = 0.0,
    this.externalRef,
  });

  final String sourceId;
  final SearchSourceKind sourceKind;
  final int? documentId;
  final String title;
  final String sectionTitle;
  final String category;
  final String format;

  /// Fragmento coincidente con marcas `[[` y `]]` alrededor de coincidencias.
  final String snippet;
  final int pageOrSection;

  /// Puntuación original del motor (mayor = más relevante).
  final double rawScore;

  /// Puntuación normalizada en `[0.0, 1.0]` dentro de su motor.
  final double normalizedScore;

  /// Puntuación final tras aplicar ponderación por origen.
  final double finalScore;

  /// Referencia adicional para proveedores externos (ej. ruta interna ZIM en Fase 3).
  final String? externalRef;

  SearchResult copyWith({
    double? normalizedScore,
    double? finalScore,
  }) {
    return SearchResult(
      sourceId: sourceId,
      sourceKind: sourceKind,
      documentId: documentId,
      title: title,
      sectionTitle: sectionTitle,
      category: category,
      format: format,
      snippet: snippet,
      pageOrSection: pageOrSection,
      rawScore: rawScore,
      normalizedScore: normalizedScore ?? this.normalizedScore,
      finalScore: finalScore ?? this.finalScore,
      externalRef: externalRef,
    );
  }
}
