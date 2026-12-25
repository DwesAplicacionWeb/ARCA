/// Formatos de documento soportados en la Fase 1.
enum DocumentFormat {
  pdf('pdf', 'PDF'),
  epub('epub', 'EPUB'),
  txt('txt', 'TXT'),
  guide('guide', 'Guía');

  const DocumentFormat(this.value, this.label);

  final String value;
  final String label;

  static DocumentFormat fromString(String raw) {
    return DocumentFormat.values.firstWhere(
      (format) => format.value == raw.toLowerCase(),
      orElse: () => DocumentFormat.txt,
    );
  }
}

/// Categorías principales de organización y filtrado.
abstract final class DocumentCategories {
  static const String firstAid = 'Primeros auxilios';
  static const String water = 'Agua potable';
  static const String orientation = 'Orientación';
  static const String shelter = 'Refugios';
  static const String preparedness = 'Preparación';
  static const String safety = 'Seguridad básica';
  static const String civilProtection = 'Protección civil';
  static const String survival = 'Supervivencia';
  static const String technical = 'Técnica';
  static const String general = 'General';

  static const List<String> all = <String>[
    firstAid,
    water,
    orientation,
    shelter,
    preparedness,
    safety,
    civilProtection,
    survival,
    technical,
    general,
  ];

  static const List<String> survivalGroup = <String>[
    water,
    orientation,
    shelter,
    preparedness,
    safety,
    civilProtection,
    survival,
  ];

  static const List<String> medicalGroup = <String>[
    firstAid,
  ];
}

/// Representa un documento o guía almacenado localmente en SQLite.
class DocumentItem {
  const DocumentItem({
    required this.id,
    required this.title,
    required this.originalFilename,
    required this.format,
    required this.category,
    required this.filePath,
    required this.fileSize,
    this.sha256,
    required this.pageCount,
    required this.needsOcr,
    required this.isFavorite,
    required this.sourceType,
    this.lastPosition,
    required this.createdAt,
    required this.updatedAt,
    this.lastOpenedAt,
  });

  final int id;
  final String title;
  final String originalFilename;
  final DocumentFormat format;
  final String category;
  final String filePath;
  final int fileSize;
  final String? sha256;
  final int pageCount;
  final bool needsOcr;
  final bool isFavorite;

  /// Origen del documento: `essential`, `package` o `user`.
  final String sourceType;
  final String? lastPosition;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? lastOpenedAt;

  bool get isEssential => sourceType == 'essential';

  factory DocumentItem.fromMap(Map<String, Object?> map) {
    return DocumentItem(
      id: map['id']! as int,
      title: map['title']! as String,
      originalFilename: map['original_filename']! as String,
      format: DocumentFormat.fromString(map['format']! as String),
      category: map['category']! as String,
      filePath: map['file_path']! as String,
      fileSize: (map['file_size'] as int?) ?? 0,
      sha256: map['sha256'] as String?,
      pageCount: (map['page_count'] as int?) ?? 0,
      needsOcr: ((map['needs_ocr'] as int?) ?? 0) == 1,
      isFavorite: ((map['is_favorite'] as int?) ?? 0) == 1,
      sourceType: (map['source_type'] as String?) ?? 'user',
      lastPosition: map['last_position'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at']! as int),
      lastOpenedAt: map['last_opened_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['last_opened_at']! as int)
          : null,
    );
  }
}

/// Representa una sección o fragmento indexado de un documento.
class DocumentChunk {
  const DocumentChunk({
    required this.id,
    required this.documentId,
    required this.chunkIndex,
    required this.pageOrSection,
    required this.sectionTitle,
    required this.content,
  });

  final int id;
  final int documentId;
  final int chunkIndex;
  final int pageOrSection;
  final String sectionTitle;
  final String content;

  factory DocumentChunk.fromMap(Map<String, Object?> map) {
    return DocumentChunk(
      id: map['id']! as int,
      documentId: map['document_id']! as int,
      chunkIndex: map['chunk_index']! as int,
      pageOrSection: map['page_or_section']! as int,
      sectionTitle: (map['section_title'] as String?) ?? '',
      content: map['content']! as String,
    );
  }
}
