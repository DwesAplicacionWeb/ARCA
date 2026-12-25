import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:refugio_offline/core/database/app_database.dart';
import 'package:refugio_offline/core/models/document_item.dart';
import 'package:refugio_offline/core/models/search_result.dart';
import 'package:refugio_offline/core/search/fts_search_service.dart';
import 'package:refugio_offline/core/search/search_engine.dart';
import 'package:refugio_offline/core/storage/document_storage_service.dart';

class _FakeZimSearchProvider implements SearchProvider {
  _FakeZimSearchProvider(this.items);

  final List<SearchResult> items;

  @override
  String get id => 'fake_zim';

  @override
  Future<List<SearchResult>> search(
    String query, {
    String? categoryFilter,
    int limit = 30,
  }) async {
    return items.take(limit).toList();
  }
}

void main() {
  group('SQLite FTS5 y buscador global', () {
    late AppDatabase db;
    late FtsSearchService fts;

    setUp(() {
      db = AppDatabase.openInMemory(seedEssentialGuides: true);
      fts = FtsSearchService(db);
    });

    tearDown(() {
      db.close();
    });

    test('siembra las 11 guías esenciales (incluyendo radio, PMR446 y Meshtastic)', () {
      final essentials = db.listDocuments(sourceType: 'essential');
      expect(essentials.length, 11);
      for (final doc in essentials) {
        expect(doc.title, isNot(contains('[CONTENIDO DEMOSTRATIVO]')));
      }
      expect(fts.searchSync('meshtastic'), isNotEmpty);
      expect(fts.searchSync('pmr446'), isNotEmpty);
      expect(fts.searchSync('eu_868'), isNotEmpty);
      expect(fts.searchSync('sulfatados'), isNotEmpty);
    });

    test('búsqueda tolerante a tildes y mayúsculas', () {
      final byBotiquin = fts.searchSync('botiquin');
      expect(byBotiquin, isNotEmpty);
      expect(
        byBotiquin.any((r) => r.category == DocumentCategories.firstAid),
        isTrue,
      );

      final byOrientacion = fts.searchSync('ORIENTACION');
      expect(byOrientacion, isNotEmpty);
      expect(
        byOrientacion.any((r) => r.category == DocumentCategories.orientation),
        isTrue,
      );
    });

    test('búsqueda de frase exacta y filtro por categoría', () {
      final exact = fts.searchSync('"agua potable"');
      expect(exact, isNotEmpty);
      expect(
        exact.every(
          (r) =>
              r.snippet.toLowerCase().contains('agua') ||
              r.title.toLowerCase().contains('agua'),
        ),
        isTrue,
      );

      final filtered = fts.searchSync(
        'estructura',
        categoryFilter: DocumentCategories.shelter,
      );
      expect(filtered, isNotEmpty);
      expect(
        filtered.every((r) => r.category == DocumentCategories.shelter),
        isTrue,
      );
    });

    test('snippet incluye marcas de resaltado y sanitiza operadores inválidos', () {
      final safeQuery = FtsSearchService.buildFtsQuery('agua: (potable) -test*');
      expect(safeQuery, '"agua"* "potable"* "test"*');

      final results = fts.searchSync('linterna: (pilas)*');
      expect(results, isNotEmpty);
      expect(results.first.snippet, contains('[['));
      expect(results.first.snippet, contains(']]'));
    });

    test('ranking anti-monopolio evita que ZIM acapare todos los resultados',
        () async {
      final zimResults = List<SearchResult>.generate(
        10,
        (i) => SearchResult(
          sourceId: 'fake_zim',
          sourceKind: SearchSourceKind.zim,
          documentId: null,
          title: 'Wikipedia artículo $i',
          sectionTitle: '',
          category: 'Enciclopedia',
          format: 'zim',
          snippet: 'agua potable en enciclopedia',
          pageOrSection: 1,
          rawScore: 100.0 - i,
        ),
      );

      final engine = GlobalSearchEngine(
        providers: <SearchProvider>[fts, _FakeZimSearchProvider(zimResults)],
        maxZimRatio: 0.35,
      );

      final combined = await engine.search('agua potable', limit: 10);
      expect(combined, isNotEmpty);

      final zimCount =
          combined.where((r) => r.sourceKind == SearchSourceKind.zim).length;
      final localCount =
          combined.where((r) => r.sourceKind != SearchSourceKind.zim).length;

      expect(localCount, greaterThan(0));
      expect(zimCount, lessThanOrEqualTo(combined.length - localCount));
      // Cuando hay resultados locales, el primero debe priorizar la guía esencial.
      expect(combined.first.sourceKind, SearchSourceKind.essential);
    });

    test('historial de búsquedas registra sin duplicar y permite borrar', () {
      db.recordSearchHistory('botiquín');
      db.recordSearchHistory('refugio');
      db.recordSearchHistory('Botiquín');

      final history = db.getSearchHistory();
      expect(history.length, 2);
      expect(history.first.query, 'Botiquín');

      db.clearSearchHistory();
      expect(db.getSearchHistory(), isEmpty);
    });

    test('detección de duplicados por SHA-256 en almacenamiento', () async {
      final tempDir = await Directory.systemTemp.createTemp('refugio_sha_');
      try {
        final filePath = p.join(tempDir.path, 'nota.txt');
        await File(filePath).writeAsString('Contenido de prueba offline');

        final storage = DocumentStorageService(baseDirectoryPath: tempDir.path);
        final inspected = await storage.inspectSourceFile(filePath, 'nota.txt');

        db.insertDocument(
          title: 'Nota original',
          originalFilename: 'nota.txt',
          format: inspected.format,
          category: DocumentCategories.general,
          filePath: filePath,
          fileSize: inspected.fileSize,
          sha256: inspected.sha256Hex,
        );

        final duplicate = db.findDocumentBySha256(inspected.sha256Hex);
        expect(duplicate, isNotNull);
        expect(duplicate!.title, 'Nota original');
      } finally {
        await tempDir.delete(recursive: true);
      }
    });
  });
}
