import 'package:flutter_test/flutter_test.dart';
import 'package:refugio_offline/core/database/app_database.dart';
import 'package:refugio_offline/core/models/search_result.dart';
import 'package:refugio_offline/core/models/zim_models.dart';
import 'package:refugio_offline/core/search/fts_search_service.dart';
import 'package:refugio_offline/core/search/search_engine.dart';
import 'package:refugio_offline/core/zim/zim_search_provider.dart';
import 'package:refugio_offline/core/zim/zim_service.dart';

class _StubZimService extends ZimService {
  const _StubZimService(this.hits);

  final List<ZimSearchHit> hits;

  @override
  bool get isSupportedPlatform => true;

  @override
  Future<List<ZimSearchHit>> searchInArchive({
    required ZimArchiveItem archive,
    required String query,
    int limit = 20,
  }) async {
    return hits.take(limit).toList();
  }
}

void main() {
  group('Enciclopedia ZIM (Fase 3)', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.openInMemory(seedEssentialGuides: true);
    });

    tearDown(() {
      db.close();
    });

    test('almacena archivos ZIM, favoritos e historial con borrado en cascada',
        () {
      final archive = ZimArchiveItem(
        id: 'wiki-med-es',
        title: 'Wikipedia Medicina (ES)',
        description: 'Selección médica sin imágenes',
        language: 'spa',
        date: '2026-12',
        creator: 'Kiwix',
        filePath: '/data/encyclopedias/wiki_med_es.zim',
        fileSize: 120 * 1024 * 1024,
        articleCount: 45000,
        mediaCount: 0,
        mainPath: 'A/Portada',
        hasFulltextIndex: true,
        addedAt: DateTime.now(),
      );

      db.upsertZimArchive(archive);
      expect(db.listZimArchives().length, 1);

      db.addZimBookmark(
        archiveId: archive.id,
        entryPath: 'A/Hipotermia',
        title: 'Hipotermia',
      );
      expect(db.listZimBookmarks().length, 1);

      db.recordZimHistory(
        archiveId: archive.id,
        entryPath: 'A/Hipotermia',
        title: 'Hipotermia',
      );
      expect(db.listZimHistory().length, 1);

      db.deleteZimArchive(archive.id);
      expect(db.listZimArchives(), isEmpty);
      expect(db.listZimBookmarks(), isEmpty);
      expect(db.listZimHistory(), isEmpty);
    });

    test('ZimSearchProvider federa resultados sin duplicar artículos en SQLite',
        () async {
      db.upsertZimArchive(
        ZimArchiveItem(
          id: 'wiki-es',
          title: 'Wikipedia ES',
          description: '',
          language: 'spa',
          date: '2026-12',
          creator: 'Kiwix',
          filePath: '/data/wiki_es.zim',
          fileSize: 1000,
          articleCount: 100,
          mediaCount: 0,
          mainPath: 'A/Main',
          hasFulltextIndex: true,
          addedAt: DateTime.now(),
        ),
      );

      final stubService = _StubZimService(
        List<ZimSearchHit>.generate(
          8,
          (i) => ZimSearchHit(
            archiveId: 'wiki-es',
            archiveTitle: 'Wikipedia ES',
            path: 'A/Agua_$i',
            title: 'Agua potable $i',
            snippet: 'Información enciclopédica sobre agua potable.',
            score: 100.0 - i,
          ),
        ),
      );

      final provider = ZimSearchProvider(
        database: db,
        zimService: stubService,
      );
      final engine = GlobalSearchEngine(
        providers: <SearchProvider>[FtsSearchService(db), provider],
        maxZimRatio: 0.35,
      );

      final results = await engine.search('agua potable', limit: 10);
      expect(results, isNotEmpty);
      expect(results.first.sourceKind, SearchSourceKind.essential);
      expect(
        results.any((r) => r.sourceKind == SearchSourceKind.zim),
        isTrue,
      );

      // Respetar filtro de otra categoría concreta.
      final filtered = await provider.search(
        'agua',
        categoryFilter: 'Primeros auxilios',
      );
      expect(filtered, isEmpty);
    });
  });
}
