import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../models/collection_item.dart';
import '../models/document_item.dart';
import '../models/map_models.dart';
import '../models/package_item.dart';
import '../models/search_history_entry.dart';
import '../models/tools_models.dart';
import '../models/zim_models.dart';
import 'essential_guides_seed.dart';
import 'medical_cards_seed.dart';

/// Estadísticas rápidas de almacenamiento e índice mostradas en Ajustes/Inicio.
class DatabaseStats {
  const DatabaseStats({
    required this.totalDocuments,
    required this.essentialDocuments,
    required this.userDocuments,
    required this.indexedChunks,
    required this.pendingOcrDocuments,
    required this.totalBytes,
  });

  final int totalDocuments;
  final int essentialDocuments;
  final int userDocuments;
  final int indexedChunks;
  final int pendingOcrDocuments;
  final int totalBytes;
}

/// Acceso centralizado a SQLite y al índice de texto completo FTS5.
class AppDatabase {
  AppDatabase._(this._db, {required this.isInMemory});

  final Database _db;
  final bool isInMemory;

  static const int schemaVersion = 6;

  /// Abre la base de datos en la ruta indicada y asegura el esquema y la semilla inicial.
  static AppDatabase openAtPath(String dbPath) {
    final db = sqlite3.open(dbPath);
    final instance = AppDatabase._(db, isInMemory: false);
    instance._configure();
    instance._migrate();
    instance.ensureEssentialGuidesSeeded();
    instance.ensureMedicalQuickCardsSeeded();
    return instance;
  }

  /// Abre una base de datos en memoria (útil para pruebas unitarias reales con FTS5).
  static AppDatabase openInMemory({bool seedEssentialGuides = true}) {
    final db = sqlite3.openInMemory();
    final instance = AppDatabase._(db, isInMemory: true);
    instance._configure();
    instance._migrate();
    if (seedEssentialGuides) {
      instance.ensureEssentialGuidesSeeded();
      instance.ensureMedicalQuickCardsSeeded();
    }
    return instance;
  }

  /// Ruta por defecto dentro del directorio de documentos de la aplicación.
  static String defaultDbPath(String appSupportDir) {
    return p.join(appSupportDir, 'refugio_offline.db');
  }

  Database get rawDb => _db;

  void _configure() {
    _db.execute('PRAGMA foreign_keys = ON;');
    // Mantiene el consumo de RAM acotado en dispositivos con 2 GB de memoria.
    _db.execute('PRAGMA cache_size = -4000;'); // ~4 MB
    _db.execute('PRAGMA temp_store = FILE;');
    if (!isInMemory) {
      _db.execute('PRAGMA journal_mode = WAL;');
      _db.execute('PRAGMA synchronous = NORMAL;');
    }
  }

  void _migrate() {
    final versionRow = _db.select('PRAGMA user_version;').first;
    final currentVersion = (versionRow.values.first as int?) ?? 0;

    if (currentVersion < 1) {
      _createSchemaV1();
    }
    if (currentVersion < 2) {
      _createSchemaV2();
    }
    if (currentVersion < 3) {
      _createSchemaV3();
    }
    if (currentVersion < 4) {
      _createSchemaV4();
    }
    if (currentVersion < 5) {
      _createSchemaV5();
    }
    if (currentVersion < 6) {
      // Esquema v6 incorpora las 11 tarjetas tácticas médicas indexadas en FTS5.
      // Se siembran también explícitamente en openAtPath / openInMemory.
    }
    if (currentVersion < schemaVersion) {
      _db.execute('PRAGMA user_version = $schemaVersion;');
    }
  }

  void _createSchemaV1() {
    _db.execute('''
      CREATE TABLE IF NOT EXISTS documents (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        original_filename TEXT NOT NULL,
        format TEXT NOT NULL,
        category TEXT NOT NULL,
        file_path TEXT NOT NULL,
        file_size INTEGER NOT NULL DEFAULT 0,
        sha256 TEXT,
        page_count INTEGER NOT NULL DEFAULT 0,
        needs_ocr INTEGER NOT NULL DEFAULT 0,
        is_favorite INTEGER NOT NULL DEFAULT 0,
        source_type TEXT NOT NULL DEFAULT 'user',
        last_position TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        last_opened_at INTEGER
      );
    ''');

    _db.execute(
      'CREATE INDEX IF NOT EXISTS idx_documents_sha256 ON documents(sha256);',
    );
    _db.execute(
      'CREATE INDEX IF NOT EXISTS idx_documents_category ON documents(category);',
    );

    _db.execute('''
      CREATE TABLE IF NOT EXISTS document_chunks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        document_id INTEGER NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
        chunk_index INTEGER NOT NULL,
        page_or_section INTEGER NOT NULL,
        section_title TEXT NOT NULL DEFAULT '',
        content TEXT NOT NULL
      );
    ''');

    _db.execute(
      'CREATE INDEX IF NOT EXISTS idx_chunks_document ON document_chunks(document_id, page_or_section);',
    );

    _db.execute('''
      CREATE VIRTUAL TABLE IF NOT EXISTS document_chunks_fts USING fts5(
        title,
        section_title,
        content,
        category UNINDEXED,
        document_id UNINDEXED,
        page_or_section UNINDEXED,
        source_type UNINDEXED,
        tokenize='unicode61 remove_diacritics 2'
      );
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS collections (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        created_at INTEGER NOT NULL
      );
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS collection_documents (
        collection_id INTEGER NOT NULL REFERENCES collections(id) ON DELETE CASCADE,
        document_id INTEGER NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
        PRIMARY KEY (collection_id, document_id)
      );
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS search_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        query TEXT NOT NULL,
        category_filter TEXT,
        created_at INTEGER NOT NULL
      );
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      );
    ''');
  }

  void _createSchemaV2() {
    _db.execute('''
      CREATE TABLE IF NOT EXISTS packages (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL,
        version TEXT NOT NULL,
        download_size INTEGER NOT NULL DEFAULT 0,
        install_size INTEGER NOT NULL DEFAULT 0,
        source TEXT NOT NULL DEFAULT '',
        license TEXT NOT NULL DEFAULT '',
        updated_at TEXT NOT NULL DEFAULT '',
        sha256 TEXT NOT NULL DEFAULT '',
        download_url TEXT,
        package_type TEXT NOT NULL DEFAULT 'file',
        local_path TEXT,
        installed_version TEXT,
        status TEXT NOT NULL DEFAULT 'available',
        downloaded_bytes INTEGER NOT NULL DEFAULT 0,
        last_error TEXT
      );
    ''');
    _db.execute(
      'CREATE INDEX IF NOT EXISTS idx_packages_category ON packages(category);',
    );
    _db.execute(
      'CREATE INDEX IF NOT EXISTS idx_packages_status ON packages(status);',
    );
  }

  void _createSchemaV3() {
    _db.execute('''
      CREATE TABLE IF NOT EXISTS zim_archives (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        language TEXT NOT NULL DEFAULT '',
        date TEXT NOT NULL DEFAULT '',
        creator TEXT NOT NULL DEFAULT '',
        file_path TEXT NOT NULL UNIQUE,
        file_size INTEGER NOT NULL DEFAULT 0,
        article_count INTEGER NOT NULL DEFAULT 0,
        media_count INTEGER NOT NULL DEFAULT 0,
        main_path TEXT NOT NULL DEFAULT '',
        has_fulltext_index INTEGER NOT NULL DEFAULT 0,
        added_at INTEGER NOT NULL
      );
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS zim_bookmarks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        archive_id TEXT NOT NULL REFERENCES zim_archives(id) ON DELETE CASCADE,
        entry_path TEXT NOT NULL,
        title TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        UNIQUE(archive_id, entry_path)
      );
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS zim_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        archive_id TEXT NOT NULL REFERENCES zim_archives(id) ON DELETE CASCADE,
        entry_path TEXT NOT NULL,
        title TEXT NOT NULL,
        opened_at INTEGER NOT NULL
      );
    ''');
  }

  void _createSchemaV4() {
    _db.execute('''
      CREATE TABLE IF NOT EXISTS map_regions (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        file_path TEXT NOT NULL UNIQUE,
        file_size INTEGER NOT NULL DEFAULT 0,
        center_lat REAL NOT NULL DEFAULT 42.6954,
        center_lng REAL NOT NULL DEFAULT -1.6761,
        default_zoom REAL NOT NULL DEFAULT 8.5,
        attribution TEXT NOT NULL DEFAULT '© OpenStreetMap contributors',
        source_name TEXT NOT NULL DEFAULT 'OpenStreetMap',
        added_at INTEGER NOT NULL
      );
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS map_favorites (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        altitude REAL,
        note TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL
      );
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS gpx_tracks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        file_path TEXT NOT NULL UNIQUE,
        point_count INTEGER NOT NULL DEFAULT 0,
        distance_km REAL NOT NULL DEFAULT 0.0,
        start_lat REAL,
        start_lng REAL,
        created_at INTEGER NOT NULL
      );
    ''');
  }

  void _createSchemaV5() {
    _db.execute('''
      CREATE TABLE IF NOT EXISTS notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        body TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL DEFAULT 'General',
        is_favorite INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      );
    ''');

    _db.execute('''
      CREATE VIRTUAL TABLE IF NOT EXISTS notes_fts USING fts5(
        title,
        body,
        category UNINDEXED,
        note_id UNINDEXED,
        tokenize='unicode61 remove_diacritics 2'
      );
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS pantry_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'Alimentos y conservas',
        quantity REAL NOT NULL DEFAULT 0,
        unit TEXT NOT NULL DEFAULT 'ud',
        min_stock REAL NOT NULL DEFAULT 0,
        location TEXT NOT NULL DEFAULT 'Despensa',
        expiration_at INTEGER,
        note TEXT NOT NULL DEFAULT '',
        updated_at INTEGER NOT NULL
      );
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS prep_checklists (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        list_name TEXT NOT NULL,
        label TEXT NOT NULL,
        checked INTEGER NOT NULL DEFAULT 0
      );
    ''');

    final count = (_db.select('SELECT COUNT(*) AS cnt FROM prep_checklists;').first['cnt'] as int?) ?? 0;
    if (count == 0) {
      const defaults = <(String, String)>[
        ('Mochila 72 h', 'Agua embotellada (mín. 2 L/persona/día)'),
        ('Mochila 72 h', 'Linterna y pilas de repuesto'),
        ('Mochila 72 h', 'Radio a pilas o dinamo'),
        ('Mochila 72 h', 'Copia en papel de documentación y teléfonos'),
        ('Mochila 72 h', 'Batería externa cargada y cables'),
        ('Mochila 72 h', 'Manta térmica y ropa de abrigo'),
        ('Kit de apagón', 'Velas o lámparas LED recargables'),
        ('Kit de apagón', 'Reserva de agua potable doméstica'),
        ('Kit de apagón', 'Conservas y alimentos no perecederos'),
        ('Kit de apagón', 'Abridor manual de latas'),
        ('Kit de apagón', 'Efectivo en billetes pequeños'),
      ];
      for (final item in defaults) {
        _db.execute(
          'INSERT INTO prep_checklists (list_name, label, checked) VALUES (?, ?, 0);',
          <Object?>[item.$1, item.$2],
        );
      }
    }
  }

  /// Inserta la estructura de guías esenciales demostrativas si aún no existe.
  void ensureEssentialGuidesSeeded() {
    final existingRows = _db.select(
      "SELECT file_path FROM documents WHERE source_type = 'essential';",
    );
    final existingPaths = existingRows
        .map((row) => row['file_path'] as String)
        .toSet();

    final missingEntries = kEssentialGuideSeed
        .where((entry) => !existingPaths.contains('essential://${entry.filename}'))
        .toList();
    if (missingEntries.isEmpty) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    _db.execute('BEGIN;');
    try {
      for (final entry in missingEntries) {
        final totalBytes = entry.sections.fold<int>(
          0,
          (sum, section) => sum + section.title.length + section.body.length,
        );

        _db.execute(
          '''
          INSERT INTO documents (
            title, original_filename, format, category, file_path,
            file_size, sha256, page_count, needs_ocr, is_favorite,
            source_type, created_at, updated_at
          ) VALUES (?, ?, 'guide', ?, ?, ?, NULL, ?, 0, 0, 'essential', ?, ?);
          ''',
          <Object?>[
            entry.title,
            entry.filename,
            entry.category,
            'essential://${entry.filename}',
            totalBytes,
            entry.sections.length,
            now,
            now,
          ],
        );

        final docId = _db.lastInsertRowId;
        for (var i = 0; i < entry.sections.length; i++) {
          final section = entry.sections[i];
          final sectionNumber = i + 1;
          _db.execute(
            '''
            INSERT INTO document_chunks (
              document_id, chunk_index, page_or_section, section_title, content
            ) VALUES (?, ?, ?, ?, ?);
            ''',
            <Object?>[
              docId,
              i,
              sectionNumber,
              section.title,
              section.body,
            ],
          );
          _db.execute(
            '''
            INSERT INTO document_chunks_fts (
              title, section_title, content, category,
              document_id, page_or_section, source_type
            ) VALUES (?, ?, ?, ?, ?, ?, ?);
            ''',
            <Object?>[
              entry.title,
              section.title,
              section.body,
              entry.category,
              docId.toString(),
              sectionNumber.toString(),
              'essential',
            ],
          );
        }
      }
      _db.execute('COMMIT;');
    } catch (_) {
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  /// Inserta e indexa en FTS5 las 11 tarjetas tácticas de primeros auxilios/trauma
  /// (uso personal) si aún no existen en la base de datos.
  void ensureMedicalQuickCardsSeeded() {
    final existing = _db.select(
      "SELECT COUNT(*) AS cnt FROM documents WHERE source_type = 'medical_card';",
    );
    final count = (existing.first['cnt'] as int?) ?? 0;
    if (count > 0) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    _db.execute('BEGIN;');
    try {
      for (final card in kMedicalQuickCards) {
        final sections = <({String title, String body})>[
          (
            title: 'Señales de alarma',
            body: '${card.summary}\n${card.warningSigns.join('\n')}',
          ),
          (
            title: 'Pasos de actuación',
            body: card.steps.join('\n'),
          ),
          (
            title: 'Qué NO hacer',
            body: card.doNot.join('\n'),
          ),
          (
            title: 'Notas de campo',
            body: '${card.fieldNotes.join('\n')}\n${card.sourceRef}',
          ),
        ];

        final totalBytes = sections.fold<int>(
          0,
          (sum, s) => sum + s.title.length + s.body.length,
        );

        _db.execute(
          '''
          INSERT INTO documents (
            title, original_filename, format, category, file_path,
            file_size, sha256, page_count, needs_ocr, is_favorite,
            source_type, created_at, updated_at
          ) VALUES (?, ?, 'guide', ?, ?, ?, NULL, ?, 0, 0, 'medical_card', ?, ?);
          ''',
          <Object?>[
            card.title,
            card.filename,
            kMedicalQuickCardsCategory,
            '$kMedicalCardPathPrefix${card.filename}',
            totalBytes,
            sections.length,
            now,
            now,
          ],
        );

        final docId = _db.lastInsertRowId;
        for (var i = 0; i < sections.length; i++) {
          final section = sections[i];
          final sectionNum = i + 1;
          _db.execute(
            '''
            INSERT INTO document_chunks (
              document_id, chunk_index, page_or_section, section_title, content
            ) VALUES (?, ?, ?, ?, ?);
            ''',
            <Object?>[
              docId,
              i,
              sectionNum,
              section.title,
              section.body,
            ],
          );
          _db.execute(
            '''
            INSERT INTO document_chunks_fts (
              title, section_title, content, category,
              document_id, page_or_section, source_type
            ) VALUES (?, ?, ?, ?, ?, ?, ?);
            ''',
            <Object?>[
              card.title,
              section.title,
              section.body,
              kMedicalQuickCardsCategory,
              docId.toString(),
              sectionNum.toString(),
              'medical_card',
            ],
          );
        }
      }
      _db.execute('COMMIT;');
    } catch (_) {
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  /// Inserta un nuevo documento y devuelve su ID.
  int insertDocument({
    required String title,
    required String originalFilename,
    required DocumentFormat format,
    required String category,
    required String filePath,
    required int fileSize,
    String? sha256,
    int pageCount = 0,
    bool needsOcr = false,
    String sourceType = 'user',
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    _db.execute(
      '''
      INSERT INTO documents (
        title, original_filename, format, category, file_path,
        file_size, sha256, page_count, needs_ocr, is_favorite,
        source_type, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?, ?);
      ''',
      <Object?>[
        title,
        originalFilename,
        format.value,
        category,
        filePath,
        fileSize,
        sha256,
        pageCount,
        needsOcr ? 1 : 0,
        sourceType,
        now,
        now,
      ],
    );
    return _db.lastInsertRowId;
  }

  /// Busca un documento ya importado con el mismo hash SHA-256.
  DocumentItem? findDocumentBySha256(String sha256) {
    final rows = _db.select(
      'SELECT * FROM documents WHERE sha256 = ? LIMIT 1;',
      <Object?>[sha256],
    );
    if (rows.isEmpty) return null;
    return DocumentItem.fromMap(rows.first);
  }

  DocumentItem? getDocumentById(int id) {
    final rows = _db.select(
      'SELECT * FROM documents WHERE id = ? LIMIT 1;',
      <Object?>[id],
    );
    if (rows.isEmpty) return null;
    return DocumentItem.fromMap(rows.first);
  }

  List<DocumentItem> listDocuments({
    String? category,
    List<String>? categories,
    String? sourceType,
    bool favoritesOnly = false,
    int? collectionId,
    String? query,
  }) {
    final where = <String>[];
    final args = <Object?>[];

    if (category != null && category.isNotEmpty) {
      where.add('d.category = ?');
      args.add(category);
    }
    if (categories != null && categories.isNotEmpty) {
      final placeholders = List<String>.filled(categories.length, '?').join(',');
      where.add('d.category IN ($placeholders)');
      args.addAll(categories);
    }
    if (sourceType != null && sourceType.isNotEmpty) {
      where.add('d.source_type = ?');
      args.add(sourceType);
    }
    if (favoritesOnly) {
      where.add('d.is_favorite = 1');
    }
    if (query != null && query.trim().isNotEmpty) {
      where.add('(LOWER(d.title) LIKE ? OR LOWER(d.original_filename) LIKE ?)');
      final pattern = '%${query.trim().toLowerCase()}%';
      args.add(pattern);
      args.add(pattern);
    }

    final join = collectionId != null
        ? 'INNER JOIN collection_documents cd ON cd.document_id = d.id'
        : '';
    if (collectionId != null) {
      where.add('cd.collection_id = ?');
      args.add(collectionId);
    }

    final whereClause = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = _db.select(
      '''
      SELECT d.* FROM documents d
      $join
      $whereClause
      ORDER BY d.is_favorite DESC, d.updated_at DESC, d.title ASC;
      ''',
      args,
    );
    return rows.map(DocumentItem.fromMap).toList();
  }

  List<DocumentChunk> getChunksForDocument(int documentId) {
    final rows = _db.select(
      '''
      SELECT * FROM document_chunks
      WHERE document_id = ?
      ORDER BY page_or_section ASC, chunk_index ASC;
      ''',
      <Object?>[documentId],
    );
    return rows.map(DocumentChunk.fromMap).toList();
  }

  /// Inserta un lote de fragmentos y sus entradas FTS5 en una transacción.
  void insertChunksBatch({
    required int documentId,
    required String title,
    required String category,
    required String sourceType,
    required List<({int chunkIndex, int pageOrSection, String sectionTitle, String content})>
        chunks,
  }) {
    if (chunks.isEmpty) return;

    final docIdStr = documentId.toString();
    _db.execute('BEGIN;');
    try {
      final chunkStmt = _db.prepare('''
        INSERT INTO document_chunks (
          document_id, chunk_index, page_or_section, section_title, content
        ) VALUES (?, ?, ?, ?, ?);
      ''');
      final ftsStmt = _db.prepare('''
        INSERT INTO document_chunks_fts (
          title, section_title, content, category,
          document_id, page_or_section, source_type
        ) VALUES (?, ?, ?, ?, ?, ?, ?);
      ''');
      try {
        for (final chunk in chunks) {
          chunkStmt.execute(<Object?>[
            documentId,
            chunk.chunkIndex,
            chunk.pageOrSection,
            chunk.sectionTitle,
            chunk.content,
          ]);
          ftsStmt.execute(<Object?>[
            title,
            chunk.sectionTitle,
            chunk.content,
            category,
            docIdStr,
            chunk.pageOrSection.toString(),
            sourceType,
          ]);
        }
      } finally {
        chunkStmt.close();
        ftsStmt.close();
      }
      _db.execute('COMMIT;');
    } catch (_) {
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  /// Elimina todos los fragmentos e índice FTS5 de un documento.
  void clearDocumentIndex(int documentId) {
    _db.execute('BEGIN;');
    try {
      _db.execute(
        'DELETE FROM document_chunks WHERE document_id = ?;',
        <Object?>[documentId],
      );
      _db.execute(
        'DELETE FROM document_chunks_fts WHERE document_id = ?;',
        <Object?>[documentId.toString()],
      );
      _db.execute('COMMIT;');
    } catch (_) {
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  void updateDocumentIndexMeta({
    required int documentId,
    required int pageCount,
    required bool needsOcr,
  }) {
    _db.execute(
      '''
      UPDATE documents
      SET page_count = ?, needs_ocr = ?, updated_at = ?
      WHERE id = ?;
      ''',
      <Object?>[
        pageCount,
        needsOcr ? 1 : 0,
        DateTime.now().millisecondsSinceEpoch,
        documentId,
      ],
    );
  }

  void renameDocument(int documentId, String newTitle) {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;

    _db.execute('BEGIN;');
    try {
      _db.execute(
        'UPDATE documents SET title = ?, updated_at = ? WHERE id = ?;',
        <Object?>[trimmed, DateTime.now().millisecondsSinceEpoch, documentId],
      );
      _db.execute(
        'UPDATE document_chunks_fts SET title = ? WHERE document_id = ?;',
        <Object?>[trimmed, documentId.toString()],
      );
      _db.execute('COMMIT;');
    } catch (_) {
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  void updateDocumentCategory(int documentId, String newCategory) {
    _db.execute('BEGIN;');
    try {
      _db.execute(
        'UPDATE documents SET category = ?, updated_at = ? WHERE id = ?;',
        <Object?>[
          newCategory,
          DateTime.now().millisecondsSinceEpoch,
          documentId,
        ],
      );
      _db.execute(
        'UPDATE document_chunks_fts SET category = ? WHERE document_id = ?;',
        <Object?>[newCategory, documentId.toString()],
      );
      _db.execute('COMMIT;');
    } catch (_) {
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  void setDocumentFavorite(int documentId, bool isFavorite) {
    _db.execute(
      'UPDATE documents SET is_favorite = ?, updated_at = ? WHERE id = ?;',
      <Object?>[
        isFavorite ? 1 : 0,
        DateTime.now().millisecondsSinceEpoch,
        documentId,
      ],
    );
  }

  void markDocumentOpened(int documentId, {String? lastPosition}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (lastPosition != null) {
      _db.execute(
        'UPDATE documents SET last_opened_at = ?, last_position = ? WHERE id = ?;',
        <Object?>[now, lastPosition, documentId],
      );
    } else {
      _db.execute(
        'UPDATE documents SET last_opened_at = ? WHERE id = ?;',
        <Object?>[now, documentId],
      );
    }
  }

  void deleteDocument(int documentId) {
    _db.execute('BEGIN;');
    try {
      _db.execute(
        'DELETE FROM document_chunks_fts WHERE document_id = ?;',
        <Object?>[documentId.toString()],
      );
      _db.execute(
        'DELETE FROM documents WHERE id = ?;',
        <Object?>[documentId],
      );
      _db.execute('COMMIT;');
    } catch (_) {
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  // --- Colecciones ---

  List<CollectionItem> listCollections() {
    final rows = _db.select('''
      SELECT c.id, c.name, c.created_at,
             COUNT(cd.document_id) AS document_count
      FROM collections c
      LEFT JOIN collection_documents cd ON cd.collection_id = c.id
      GROUP BY c.id
      ORDER BY c.name ASC;
    ''');
    return rows.map(CollectionItem.fromMap).toList();
  }

  int createCollection(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('El nombre de la colección no puede estar vacío.');
    }
    _db.execute(
      'INSERT INTO collections (name, created_at) VALUES (?, ?);',
      <Object?>[trimmed, DateTime.now().millisecondsSinceEpoch],
    );
    return _db.lastInsertRowId;
  }

  void deleteCollection(int collectionId) {
    _db.execute(
      'DELETE FROM collections WHERE id = ?;',
      <Object?>[collectionId],
    );
  }

  Set<int> getCollectionIdsForDocument(int documentId) {
    final rows = _db.select(
      'SELECT collection_id FROM collection_documents WHERE document_id = ?;',
      <Object?>[documentId],
    );
    return rows.map((row) => row['collection_id']! as int).toSet();
  }

  void setDocumentCollections(int documentId, Set<int> collectionIds) {
    _db.execute('BEGIN;');
    try {
      _db.execute(
        'DELETE FROM collection_documents WHERE document_id = ?;',
        <Object?>[documentId],
      );
      for (final collectionId in collectionIds) {
        _db.execute(
          'INSERT INTO collection_documents (collection_id, document_id) VALUES (?, ?);',
          <Object?>[collectionId, documentId],
        );
      }
      _db.execute('COMMIT;');
    } catch (_) {
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  // --- Historial de búsquedas ---

  void recordSearchHistory(String query, {String? categoryFilter}) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;

    _db.execute(
      'DELETE FROM search_history WHERE LOWER(query) = LOWER(?);',
      <Object?>[trimmed],
    );
    _db.execute(
      '''
      INSERT INTO search_history (query, category_filter, created_at)
      VALUES (?, ?, ?);
      ''',
      <Object?>[
        trimmed,
        categoryFilter,
        DateTime.now().millisecondsSinceEpoch,
      ],
    );
    _db.execute('''
      DELETE FROM search_history
      WHERE id NOT IN (
        SELECT id FROM search_history ORDER BY created_at DESC LIMIT 30
      );
    ''');
  }

  List<SearchHistoryEntry> getSearchHistory({int limit = 15}) {
    final rows = _db.select(
      'SELECT * FROM search_history ORDER BY created_at DESC, id DESC LIMIT ?;',
      <Object?>[limit],
    );
    return rows.map(SearchHistoryEntry.fromMap).toList();
  }

  void clearSearchHistory() {
    _db.execute('DELETE FROM search_history;');
  }

  // --- Paquetes descargables e importados ---

  List<PackageItem> listPackages({
    String? category,
    bool installedOnly = false,
  }) {
    final where = <String>[];
    final args = <Object?>[];

    if (category != null && category.trim().isNotEmpty) {
      where.add('category = ?');
      args.add(category.trim());
    }
    if (installedOnly) {
      where.add("status IN ('installed', 'update_available')");
    }

    final whereClause = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = _db.select(
      '''
      SELECT * FROM packages
      $whereClause
      ORDER BY
        CASE status
          WHEN 'downloading' THEN 0
          WHEN 'verifying' THEN 1
          WHEN 'paused' THEN 2
          WHEN 'update_available' THEN 3
          WHEN 'installed' THEN 4
          ELSE 5
        END,
        category ASC,
        name ASC;
      ''',
      args,
    );
    return rows.map(PackageItem.fromMap).toList();
  }

  PackageItem? getPackageById(String id) {
    final rows = _db.select(
      'SELECT * FROM packages WHERE id = ? LIMIT 1;',
      <Object?>[id],
    );
    if (rows.isEmpty) return null;
    return PackageItem.fromMap(rows.first);
  }

  /// Inserta o actualiza los metadatos de un paquete procedente de un manifiesto
  /// sin perder el estado local de instalación ni el progreso existente.
  void upsertPackagesFromManifest(List<PackageItem> manifestPackages) {
    _db.execute('BEGIN;');
    try {
      for (final pkg in manifestPackages) {
        final existing = getPackageById(pkg.id);
        if (existing == null) {
          _db.execute(
            '''
            INSERT INTO packages (
              id, name, description, category, version, download_size,
              install_size, source, license, updated_at, sha256,
              download_url, package_type, local_path, installed_version,
              status, downloaded_bytes, last_error
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, NULL, 'available', 0, NULL);
            ''',
            <Object?>[
              pkg.id,
              pkg.name,
              pkg.description,
              pkg.category,
              pkg.version,
              pkg.downloadSize,
              pkg.installSize,
              pkg.source,
              pkg.license,
              pkg.updatedAt,
              pkg.sha256,
              pkg.downloadUrl,
              pkg.packageType,
            ],
          );
        } else {
          final hasUpdate = existing.isInstalled &&
              existing.installedVersion != null &&
              existing.installedVersion != pkg.version;
          final nextStatus = hasUpdate
              ? PackageInstallStatus.updateAvailable.value
              : existing.status.value;
          _db.execute(
            '''
            UPDATE packages SET
              name = ?,
              description = ?,
              category = ?,
              version = ?,
              download_size = ?,
              install_size = ?,
              source = ?,
              license = ?,
              updated_at = ?,
              sha256 = ?,
              download_url = ?,
              package_type = ?,
              status = ?
            WHERE id = ?;
            ''',
            <Object?>[
              pkg.name,
              pkg.description,
              pkg.category,
              pkg.version,
              pkg.downloadSize,
              pkg.installSize,
              pkg.source,
              pkg.license,
              pkg.updatedAt,
              pkg.sha256,
              pkg.downloadUrl,
              pkg.packageType,
              nextStatus,
              pkg.id,
            ],
          );
        }
      }
      _db.execute('COMMIT;');
    } catch (_) {
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  /// Guarda un paquete completo (ej. importado manualmente desde almacenamiento externo).
  void upsertPackageDirect(PackageItem pkg) {
    _db.execute(
      '''
      INSERT INTO packages (
        id, name, description, category, version, download_size,
        install_size, source, license, updated_at, sha256,
        download_url, package_type, local_path, installed_version,
        status, downloaded_bytes, last_error
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        name = excluded.name,
        description = excluded.description,
        category = excluded.category,
        version = excluded.version,
        download_size = excluded.download_size,
        install_size = excluded.install_size,
        source = excluded.source,
        license = excluded.license,
        updated_at = excluded.updated_at,
        sha256 = excluded.sha256,
        download_url = excluded.download_url,
        package_type = excluded.package_type,
        local_path = excluded.local_path,
        installed_version = excluded.installed_version,
        status = excluded.status,
        downloaded_bytes = excluded.downloaded_bytes,
        last_error = excluded.last_error;
      ''',
      <Object?>[
        pkg.id,
        pkg.name,
        pkg.description,
        pkg.category,
        pkg.version,
        pkg.downloadSize,
        pkg.installSize,
        pkg.source,
        pkg.license,
        pkg.updatedAt,
        pkg.sha256,
        pkg.downloadUrl,
        pkg.packageType,
        pkg.localPath,
        pkg.installedVersion,
        pkg.status.value,
        pkg.downloadedBytes,
        pkg.lastError,
      ],
    );
  }

  void updatePackageProgress({
    required String packageId,
    required PackageInstallStatus status,
    int? downloadedBytes,
    String? localPath,
    String? installedVersion,
    String? lastError,
    bool clearError = false,
  }) {
    final existing = getPackageById(packageId);
    if (existing == null) return;

    _db.execute(
      '''
      UPDATE packages SET
        status = ?,
        downloaded_bytes = ?,
        local_path = ?,
        installed_version = ?,
        last_error = ?
      WHERE id = ?;
      ''',
      <Object?>[
        status.value,
        downloadedBytes ?? existing.downloadedBytes,
        localPath ?? existing.localPath,
        installedVersion ?? existing.installedVersion,
        clearError ? null : (lastError ?? existing.lastError),
        packageId,
      ],
    );
  }

  void resetPackageToAvailable(String packageId) {
    _db.execute(
      '''
      UPDATE packages SET
        status = 'available',
        downloaded_bytes = 0,
        local_path = NULL,
        installed_version = NULL,
        last_error = NULL
      WHERE id = ?;
      ''',
      <Object?>[packageId],
    );
  }

  void deletePackageRecord(String packageId) {
    _db.execute('DELETE FROM packages WHERE id = ?;', <Object?>[packageId]);
  }

  // --- Enciclopedia ZIM (Fase 3) ---

  void upsertZimArchive(ZimArchiveItem item) {
    _db.execute(
      '''
      INSERT INTO zim_archives (
        id, title, description, language, date, creator, file_path,
        file_size, article_count, media_count, main_path,
        has_fulltext_index, added_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        title = excluded.title,
        description = excluded.description,
        language = excluded.language,
        date = excluded.date,
        creator = excluded.creator,
        file_path = excluded.file_path,
        file_size = excluded.file_size,
        article_count = excluded.article_count,
        media_count = excluded.media_count,
        main_path = excluded.main_path,
        has_fulltext_index = excluded.has_fulltext_index;
      ''',
      <Object?>[
        item.id,
        item.title,
        item.description,
        item.language,
        item.date,
        item.creator,
        item.filePath,
        item.fileSize,
        item.articleCount,
        item.mediaCount,
        item.mainPath,
        item.hasFulltextIndex ? 1 : 0,
        item.addedAt.millisecondsSinceEpoch,
      ],
    );
  }

  List<ZimArchiveItem> listZimArchives() {
    final rows = _db.select(
      'SELECT * FROM zim_archives ORDER BY title ASC;',
    );
    return rows.map(ZimArchiveItem.fromMap).toList();
  }

  ZimArchiveItem? getZimArchiveById(String id) {
    final rows = _db.select(
      'SELECT * FROM zim_archives WHERE id = ? LIMIT 1;',
      <Object?>[id],
    );
    if (rows.isEmpty) return null;
    return ZimArchiveItem.fromMap(rows.first);
  }

  void deleteZimArchive(String id) {
    _db.execute('DELETE FROM zim_archives WHERE id = ?;', <Object?>[id]);
  }

  void addZimBookmark({
    required String archiveId,
    required String entryPath,
    required String title,
  }) {
    _db.execute(
      '''
      INSERT INTO zim_bookmarks (archive_id, entry_path, title, created_at)
      VALUES (?, ?, ?, ?)
      ON CONFLICT(archive_id, entry_path) DO UPDATE SET
        title = excluded.title,
        created_at = excluded.created_at;
      ''',
      <Object?>[
        archiveId,
        entryPath,
        title,
        DateTime.now().millisecondsSinceEpoch,
      ],
    );
  }

  void removeZimBookmark(String archiveId, String entryPath) {
    _db.execute(
      'DELETE FROM zim_bookmarks WHERE archive_id = ? AND entry_path = ?;',
      <Object?>[archiveId, entryPath],
    );
  }

  List<ZimBookmarkItem> listZimBookmarks() {
    final rows = _db.select(
      'SELECT * FROM zim_bookmarks ORDER BY created_at DESC, id DESC;',
    );
    return rows.map(ZimBookmarkItem.fromMap).toList();
  }

  void recordZimHistory({
    required String archiveId,
    required String entryPath,
    required String title,
  }) {
    _db.execute(
      'DELETE FROM zim_history WHERE archive_id = ? AND entry_path = ?;',
      <Object?>[archiveId, entryPath],
    );
    _db.execute(
      '''
      INSERT INTO zim_history (archive_id, entry_path, title, opened_at)
      VALUES (?, ?, ?, ?);
      ''',
      <Object?>[
        archiveId,
        entryPath,
        title,
        DateTime.now().millisecondsSinceEpoch,
      ],
    );
    _db.execute('''
      DELETE FROM zim_history
      WHERE id NOT IN (
        SELECT id FROM zim_history ORDER BY opened_at DESC, id DESC LIMIT 50
      );
    ''');
  }

  List<ZimHistoryItem> listZimHistory({int limit = 25}) {
    final rows = _db.select(
      'SELECT * FROM zim_history ORDER BY opened_at DESC, id DESC LIMIT ?;',
      <Object?>[limit],
    );
    return rows.map(ZimHistoryItem.fromMap).toList();
  }

  void clearZimHistory() {
    _db.execute('DELETE FROM zim_history;');
  }

  // --- Mapas offline, favoritos y rutas GPX (Fase 4) ---

  void upsertMapRegion(MapRegionItem region) {
    _db.execute(
      '''
      INSERT INTO map_regions (
        id, name, file_path, file_size, center_lat, center_lng,
        default_zoom, attribution, source_name, added_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        name = excluded.name,
        file_path = excluded.file_path,
        file_size = excluded.file_size,
        center_lat = excluded.center_lat,
        center_lng = excluded.center_lng,
        default_zoom = excluded.default_zoom,
        attribution = excluded.attribution,
        source_name = excluded.source_name;
      ''',
      <Object?>[
        region.id,
        region.name,
        region.filePath,
        region.fileSize,
        region.centerLat,
        region.centerLng,
        region.defaultZoom,
        region.attribution,
        region.sourceName,
        region.addedAt.millisecondsSinceEpoch,
      ],
    );
  }

  List<MapRegionItem> listMapRegions() {
    final rows = _db.select('SELECT * FROM map_regions ORDER BY name ASC;');
    return rows.map(MapRegionItem.fromMap).toList();
  }

  void deleteMapRegion(String id) {
    _db.execute('DELETE FROM map_regions WHERE id = ?;', <Object?>[id]);
  }

  int addMapFavorite({
    required String name,
    required double latitude,
    required double longitude,
    double? altitude,
    String note = '',
  }) {
    _db.execute(
      '''
      INSERT INTO map_favorites (name, latitude, longitude, altitude, note, created_at)
      VALUES (?, ?, ?, ?, ?, ?);
      ''',
      <Object?>[
        name.trim(),
        latitude,
        longitude,
        altitude,
        note.trim(),
        DateTime.now().millisecondsSinceEpoch,
      ],
    );
    return _db.lastInsertRowId;
  }

  List<MapFavoriteItem> listMapFavorites() {
    final rows = _db.select(
      'SELECT * FROM map_favorites ORDER BY created_at DESC, id DESC;',
    );
    return rows.map(MapFavoriteItem.fromMap).toList();
  }

  void deleteMapFavorite(int id) {
    _db.execute('DELETE FROM map_favorites WHERE id = ?;', <Object?>[id]);
  }

  int upsertGpxTrack({
    required String name,
    required String filePath,
    required int pointCount,
    required double distanceKm,
    double? startLat,
    double? startLng,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    _db.execute(
      '''
      INSERT INTO gpx_tracks (
        name, file_path, point_count, distance_km, start_lat, start_lng, created_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(file_path) DO UPDATE SET
        name = excluded.name,
        point_count = excluded.point_count,
        distance_km = excluded.distance_km,
        start_lat = excluded.start_lat,
        start_lng = excluded.start_lng;
      ''',
      <Object?>[
        name,
        filePath,
        pointCount,
        distanceKm,
        startLat,
        startLng,
        now,
      ],
    );
    final row = _db.select(
      'SELECT id FROM gpx_tracks WHERE file_path = ? LIMIT 1;',
      <Object?>[filePath],
    ).first;
    return row['id']! as int;
  }

  List<GpxTrackItem> listGpxTracks() {
    final rows = _db.select(
      'SELECT * FROM gpx_tracks ORDER BY created_at DESC, id DESC;',
    );
    return rows.map(GpxTrackItem.fromMap).toList();
  }

  void deleteGpxTrack(int id) {
    _db.execute('DELETE FROM gpx_tracks WHERE id = ?;', <Object?>[id]);
  }

  // --- Notas locales con índice FTS5 (Fase 5) ---

  int createNote({
    required String title,
    required String body,
    String category = 'General',
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    _db.execute('BEGIN;');
    try {
      _db.execute(
        '''
        INSERT INTO notes (title, body, category, is_favorite, created_at, updated_at)
        VALUES (?, ?, ?, 0, ?, ?);
        ''',
        <Object?>[title.trim(), body.trim(), category, now, now],
      );
      final id = _db.lastInsertRowId;
      _db.execute(
        '''
        INSERT INTO notes_fts (title, body, category, note_id)
        VALUES (?, ?, ?, ?);
        ''',
        <Object?>[title.trim(), body.trim(), category, id.toString()],
      );
      _db.execute('COMMIT;');
      return id;
    } catch (_) {
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  void updateNote({
    required int id,
    required String title,
    required String body,
    required String category,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    _db.execute('BEGIN;');
    try {
      _db.execute(
        '''
        UPDATE notes SET title = ?, body = ?, category = ?, updated_at = ?
        WHERE id = ?;
        ''',
        <Object?>[title.trim(), body.trim(), category, now, id],
      );
      _db.execute(
        'DELETE FROM notes_fts WHERE note_id = ?;',
        <Object?>[id.toString()],
      );
      _db.execute(
        '''
        INSERT INTO notes_fts (title, body, category, note_id)
        VALUES (?, ?, ?, ?);
        ''',
        <Object?>[title.trim(), body.trim(), category, id.toString()],
      );
      _db.execute('COMMIT;');
    } catch (_) {
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  void setNoteFavorite(int id, bool favorite) {
    _db.execute(
      'UPDATE notes SET is_favorite = ?, updated_at = ? WHERE id = ?;',
      <Object?>[favorite ? 1 : 0, DateTime.now().millisecondsSinceEpoch, id],
    );
  }

  void deleteNote(int id) {
    _db.execute('BEGIN;');
    try {
      _db.execute(
        'DELETE FROM notes_fts WHERE note_id = ?;',
        <Object?>[id.toString()],
      );
      _db.execute('DELETE FROM notes WHERE id = ?;', <Object?>[id]);
      _db.execute('COMMIT;');
    } catch (_) {
      _db.execute('ROLLBACK;');
      rethrow;
    }
  }

  List<NoteItem> listNotes({String? query, bool favoritesOnly = false}) {
    final where = <String>[];
    final args = <Object?>[];
    if (favoritesOnly) where.add('is_favorite = 1');
    if (query != null && query.trim().isNotEmpty) {
      final ptn = '%${query.trim().toLowerCase()}%';
      where.add('(LOWER(title) LIKE ? OR LOWER(body) LIKE ?)');
      args.add(ptn);
      args.add(ptn);
    }
    final whereClause = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = _db.select(
      '''
      SELECT * FROM notes
      $whereClause
      ORDER BY is_favorite DESC, updated_at DESC, id DESC;
      ''',
      args,
    );
    return rows.map(NoteItem.fromMap).toList();
  }

  // --- Despensa y preparación / Prepper (Fase 5) ---

  int addPantryItem({
    required String name,
    required String category,
    required double quantity,
    required String unit,
    double minStock = 0,
    String location = 'Despensa',
    DateTime? expirationDate,
    String note = '',
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    _db.execute(
      '''
      INSERT INTO pantry_items (
        name, category, quantity, unit, min_stock, location,
        expiration_at, note, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
      ''',
      <Object?>[
        name.trim(),
        category,
        quantity < 0 ? 0 : quantity,
        unit.trim().isEmpty ? 'ud' : unit.trim(),
        minStock < 0 ? 0 : minStock,
        location,
        expirationDate?.millisecondsSinceEpoch,
        note.trim(),
        now,
      ],
    );
    return _db.lastInsertRowId;
  }

  void updatePantryQuantity(int id, double newQuantity) {
    _db.execute(
      'UPDATE pantry_items SET quantity = ?, updated_at = ? WHERE id = ?;',
      <Object?>[
        newQuantity < 0 ? 0 : newQuantity,
        DateTime.now().millisecondsSinceEpoch,
        id,
      ],
    );
  }

  void deletePantryItem(int id) {
    _db.execute('DELETE FROM pantry_items WHERE id = ?;', <Object?>[id]);
  }

  /// Ordena en FEFO (primero en caducar, primero en salir).
  List<PantryItem> listPantryItems({String? category, String? location}) {
    final where = <String>[];
    final args = <Object?>[];
    if (category != null && category.trim().isNotEmpty) {
      where.add('category = ?');
      args.add(category.trim());
    }
    if (location != null && location.trim().isNotEmpty) {
      where.add('location = ?');
      args.add(location.trim());
    }
    final whereClause = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = _db.select(
      '''
      SELECT * FROM pantry_items
      $whereClause
      ORDER BY
        CASE WHEN expiration_at IS NULL THEN 1 ELSE 0 END ASC,
        expiration_at ASC,
        name ASC;
      ''',
      args,
    );
    return rows.map(PantryItem.fromMap).toList();
  }

  List<PrepChecklistItem> listPrepChecklist(String listName) {
    final rows = _db.select(
      'SELECT * FROM prep_checklists WHERE list_name = ? ORDER BY id ASC;',
      <Object?>[listName],
    );
    return rows.map(PrepChecklistItem.fromMap).toList();
  }

  int addPrepChecklistItem(String listName, String label) {
    _db.execute(
      'INSERT INTO prep_checklists (list_name, label, checked) VALUES (?, ?, 0);',
      <Object?>[listName, label.trim()],
    );
    return _db.lastInsertRowId;
  }

  void togglePrepChecklistItem(int id, bool checked) {
    _db.execute(
      'UPDATE prep_checklists SET checked = ? WHERE id = ?;',
      <Object?>[checked ? 1 : 0, id],
    );
  }

  void deletePrepChecklistItem(int id) {
    _db.execute('DELETE FROM prep_checklists WHERE id = ?;', <Object?>[id]);
  }

  // --- Ajustes ---

  String? getSetting(String key) {
    final rows = _db.select(
      'SELECT value FROM app_settings WHERE key = ? LIMIT 1;',
      <Object?>[key],
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  void setSetting(String key, String value) {
    _db.execute(
      '''
      INSERT INTO app_settings (key, value) VALUES (?, ?)
      ON CONFLICT(key) DO UPDATE SET value = excluded.value;
      ''',
      <Object?>[key, value],
    );
  }

  DatabaseStats getStats() {
    final docRow = _db.select('''
      SELECT
        COUNT(*) AS total,
        SUM(CASE WHEN source_type = 'essential' THEN 1 ELSE 0 END) AS essential,
        SUM(CASE WHEN source_type = 'user' THEN 1 ELSE 0 END) AS user_docs,
        SUM(CASE WHEN needs_ocr = 1 THEN 1 ELSE 0 END) AS ocr_docs,
        COALESCE(SUM(file_size), 0) AS total_bytes
      FROM documents;
    ''').first;
    final chunkRow = _db.select(
      'SELECT COUNT(*) AS cnt FROM document_chunks;',
    ).first;

    return DatabaseStats(
      totalDocuments: (docRow['total'] as int?) ?? 0,
      essentialDocuments: (docRow['essential'] as int?) ?? 0,
      userDocuments: (docRow['user_docs'] as int?) ?? 0,
      indexedChunks: (chunkRow['cnt'] as int?) ?? 0,
      pendingOcrDocuments: (docRow['ocr_docs'] as int?) ?? 0,
      totalBytes: (docRow['total_bytes'] as int?) ?? 0,
    );
  }

  void close() {
    _db.close();
  }
}
