/// Entrada registrada en el historial local de búsquedas.
class SearchHistoryEntry {
  const SearchHistoryEntry({
    required this.id,
    required this.query,
    this.categoryFilter,
    required this.createdAt,
  });

  final int id;
  final String query;
  final String? categoryFilter;
  final DateTime createdAt;

  factory SearchHistoryEntry.fromMap(Map<String, Object?> map) {
    return SearchHistoryEntry(
      id: map['id']! as int,
      query: map['query']! as String,
      categoryFilter: map['category_filter'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
    );
  }
}
