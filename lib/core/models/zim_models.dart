/// Metadatos de un archivo `.zim` registrado en la enciclopedia offline.
class ZimArchiveItem {
  const ZimArchiveItem({
    required this.id,
    required this.title,
    required this.description,
    required this.language,
    required this.date,
    required this.creator,
    required this.filePath,
    required this.fileSize,
    required this.articleCount,
    required this.mediaCount,
    required this.mainPath,
    required this.hasFulltextIndex,
    required this.addedAt,
  });

  final String id;
  final String title;
  final String description;
  final String language;
  final String date;
  final String creator;
  final String filePath;
  final int fileSize;
  final int articleCount;
  final int mediaCount;
  final String mainPath;
  final bool hasFulltextIndex;
  final DateTime addedAt;

  factory ZimArchiveItem.fromMap(Map<String, Object?> map) {
    return ZimArchiveItem(
      id: map['id']! as String,
      title: (map['title'] as String?) ?? 'Enciclopedia ZIM',
      description: (map['description'] as String?) ?? '',
      language: (map['language'] as String?) ?? '',
      date: (map['date'] as String?) ?? '',
      creator: (map['creator'] as String?) ?? '',
      filePath: map['file_path']! as String,
      fileSize: (map['file_size'] as int?) ?? 0,
      articleCount: (map['article_count'] as int?) ?? 0,
      mediaCount: (map['media_count'] as int?) ?? 0,
      mainPath: (map['main_path'] as String?) ?? '',
      hasFulltextIndex: ((map['has_fulltext_index'] as int?) ?? 0) == 1,
      addedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['added_at'] as int?) ?? 0,
      ),
    );
  }
}

/// Favorito guardado dentro de un archivo ZIM.
class ZimBookmarkItem {
  const ZimBookmarkItem({
    required this.id,
    required this.archiveId,
    required this.entryPath,
    required this.title,
    required this.createdAt,
  });

  final int id;
  final String archiveId;
  final String entryPath;
  final String title;
  final DateTime createdAt;

  factory ZimBookmarkItem.fromMap(Map<String, Object?> map) {
    return ZimBookmarkItem(
      id: map['id']! as int,
      archiveId: map['archive_id']! as String,
      entryPath: map['entry_path']! as String,
      title: map['title']! as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
    );
  }
}

/// Entrada del historial de lectura ZIM.
class ZimHistoryItem {
  const ZimHistoryItem({
    required this.id,
    required this.archiveId,
    required this.entryPath,
    required this.title,
    required this.openedAt,
  });

  final int id;
  final String archiveId;
  final String entryPath;
  final String title;
  final DateTime openedAt;

  factory ZimHistoryItem.fromMap(Map<String, Object?> map) {
    return ZimHistoryItem(
      id: map['id']! as int,
      archiveId: map['archive_id']! as String,
      entryPath: map['entry_path']! as String,
      title: map['title']! as String,
      openedAt: DateTime.fromMillisecondsSinceEpoch(map['opened_at']! as int),
    );
  }
}

/// Resultado de búsqueda devuelto por `libzim`.
class ZimSearchHit {
  const ZimSearchHit({
    required this.archiveId,
    required this.archiveTitle,
    required this.path,
    required this.title,
    required this.snippet,
    required this.score,
  });

  final String archiveId;
  final String archiveTitle;
  final String path;
  final String title;
  final String snippet;
  final double score;

  factory ZimSearchHit.fromChannelMap(Map<Object?, Object?> map) {
    return ZimSearchHit(
      archiveId: (map['archiveId'] as String?) ?? '',
      archiveTitle: (map['archiveTitle'] as String?) ?? 'Wikipedia',
      path: (map['path'] as String?) ?? '',
      title: (map['title'] as String?) ?? 'Artículo',
      snippet: (map['snippet'] as String?) ?? '',
      score: (map['score'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
