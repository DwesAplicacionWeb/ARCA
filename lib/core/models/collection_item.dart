/// Colección personal para agrupar documentos en la biblioteca.
class CollectionItem {
  const CollectionItem({
    required this.id,
    required this.name,
    required this.createdAt,
    this.documentCount = 0,
  });

  final int id;
  final String name;
  final DateTime createdAt;
  final int documentCount;

  factory CollectionItem.fromMap(Map<String, Object?> map) {
    return CollectionItem(
      id: map['id']! as int,
      name: map['name']! as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
      documentCount: (map['document_count'] as int?) ?? 0,
    );
  }
}
