/// Nota local guardada en SQLite e indexada en FTS5 para el buscador global.
class NoteItem {
  const NoteItem({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.isFavorite,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String title;
  final String body;
  final String category;
  final bool isFavorite;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory NoteItem.fromMap(Map<String, Object?> map) {
    return NoteItem(
      id: map['id']! as int,
      title: map['title']! as String,
      body: (map['body'] as String?) ?? '',
      category: (map['category'] as String?) ?? 'General',
      isFavorite: ((map['is_favorite'] as int?) ?? 0) == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at']! as int),
    );
  }
}

/// Estado de caducidad FEFO de un artículo de la despensa.
enum ExpirationStatus {
  none('Sin caducidad'),
  ok('En fecha'),
  expiringSoon('Caduca pronto'),
  expired('Caducado');

  const ExpirationStatus(this.label);
  final String label;
}

/// Artículo del módulo Despensa y preparación (Prepper).
class PantryItem {
  const PantryItem({
    required this.id,
    required this.name,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.minStock,
    required this.location,
    this.expirationDate,
    this.note = '',
    required this.updatedAt,
  });

  final int id;
  final String name;
  final String category;
  final double quantity;
  final String unit;
  final double minStock;
  final String location;
  final DateTime? expirationDate;
  final String note;
  final DateTime updatedAt;

  bool get isLowStock => minStock > 0 && quantity < minStock;

  ExpirationStatus getExpirationStatus([DateTime? referenceDate]) {
    final exp = expirationDate;
    if (exp == null) return ExpirationStatus.none;
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expDay = DateTime(exp.year, exp.month, exp.day);
    if (expDay.isBefore(today)) return ExpirationStatus.expired;
    if (expDay.difference(today).inDays <= 30) {
      return ExpirationStatus.expiringSoon;
    }
    return ExpirationStatus.ok;
  }

  factory PantryItem.fromMap(Map<String, Object?> map) {
    final expMs = map['expiration_at'] as int?;
    return PantryItem(
      id: map['id']! as int,
      name: map['name']! as String,
      category: (map['category'] as String?) ?? 'Alimentos',
      quantity: (map['quantity'] as num?)?.toDouble() ?? 0.0,
      unit: (map['unit'] as String?) ?? 'ud',
      minStock: (map['min_stock'] as num?)?.toDouble() ?? 0.0,
      location: (map['location'] as String?) ?? 'Despensa',
      expirationDate:
          expMs != null ? DateTime.fromMillisecondsSinceEpoch(expMs) : null,
      note: (map['note'] as String?) ?? '',
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at']! as int),
    );
  }
}

/// Elemento de lista de verificación offline (mochila 72 h, kit de apagón, etc.).
class PrepChecklistItem {
  const PrepChecklistItem({
    required this.id,
    required this.listName,
    required this.label,
    required this.checked,
  });

  final int id;
  final String listName;
  final String label;
  final bool checked;

  factory PrepChecklistItem.fromMap(Map<String, Object?> map) {
    return PrepChecklistItem(
      id: map['id']! as int,
      listName: map['list_name']! as String,
      label: map['label']! as String,
      checked: ((map['checked'] as int?) ?? 0) == 1,
    );
  }
}

abstract final class PantryCategories {
  static const String water = 'Agua';
  static const String food = 'Alimentos y conservas';
  static const String energy = 'Pilas y energía';
  static const String hygiene = 'Higiene';
  static const String firstAid = 'Botiquín';
  static const String tools = 'Equipo y herramientas';
  static const String other = 'Otros';

  static const List<String> all = <String>[
    water,
    food,
    energy,
    hygiene,
    firstAid,
    tools,
    other,
  ];
}

abstract final class PantryLocations {
  static const List<String> all = <String>[
    'Despensa',
    'Cocina',
    'Trastero',
    'Mochila 72 h',
    'Coche',
    'Botiquín',
  ];
}

abstract final class PrepListNames {
  static const String kit72h = 'Mochila 72 h';
  static const String blackout = 'Kit de apagón';

  static const List<String> all = <String>[kit72h, blackout];
}
