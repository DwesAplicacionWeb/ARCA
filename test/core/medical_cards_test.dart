import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:refugio_offline/app/app_state.dart';
import 'package:refugio_offline/core/database/app_database.dart';
import 'package:refugio_offline/core/database/medical_cards_seed.dart';
import 'package:refugio_offline/core/models/search_result.dart';
import 'package:refugio_offline/core/search/fts_search_service.dart';
import 'package:refugio_offline/core/search/search_engine.dart';
import 'package:refugio_offline/core/storage/document_storage_service.dart';
import 'package:refugio_offline/features/library/document_viewer_screen.dart';
import 'package:refugio_offline/features/medical/medical_screen.dart';
import 'package:refugio_offline/shared/theme/app_theme.dart';

class _ManyChunksSameDocProvider implements SearchProvider {
  @override
  String get id => 'many_chunks';

  @override
  Future<List<SearchResult>> search(
    String query, {
    String? categoryFilter,
    int limit = 30,
  }) async {
    return List<SearchResult>.generate(
      10,
      (i) => SearchResult(
        sourceId: id,
        sourceKind: SearchSourceKind.user,
        documentId: 999,
        title: 'Libro gigante 800 páginas',
        sectionTitle: 'Página ${i + 1}',
        category: 'Primeros auxilios',
        format: 'pdf',
        snippet: 'Coincidencia $i sobre torniquete',
        pageOrSection: i + 1,
        rawScore: 50.0 - i,
      ),
    );
  }
}

void main() {
  group('Tarjetas tácticas médicas y límite por documento', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.openInMemory(seedEssentialGuides: true);
    });

    tearDown(() {
      db.close();
    });

    test('siembra e indexa en FTS5 las 11 tarjetas tácticas médicas', () async {
      final cards = db.listDocuments(sourceType: 'medical_card');
      expect(cards.length, kMedicalQuickCards.length);
      expect(cards.length, 11);

      final engine = GlobalSearchEngine(
        providers: <SearchProvider>[FtsSearchService(db)],
      );

      for (final term in <String>[
        'torniquete',
        'xabcde',
        'hipotermia',
        'quemaduras',
        'sample',
      ]) {
        final hits = await engine.search(term);
        expect(
          hits.any((r) => r.sourceKind == SearchSourceKind.medicalCard),
          isTrue,
          reason: 'Debe encontrar tarjeta táctica para "$term"',
        );
      }
    });

    test('GlobalSearchEngine limita resultados por mismo documento a 3',
        () async {
      final engine = GlobalSearchEngine(
        providers: <SearchProvider>[
          FtsSearchService(db),
          _ManyChunksSameDocProvider(),
        ],
        maxResultsPerDocument: 3,
      );

      final results = await engine.search('torniquete', limit: 20);
      final fromBigBook =
          results.where((r) => r.documentId == 999).toList();
      expect(fromBigBook.length, 3);
      // La tarjeta táctica rápida (peso 1.35) debe salir por encima del libro PDF (peso 1.10).
      expect(results.first.sourceKind, SearchSourceKind.medicalCard);
    });

    testWidgets(
      'MedicalScreen y DocumentViewerScreen (tarjeta táctica) renderizan sin overflow en 320x568',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final appState = AppState(
          database: db,
          storageService: DocumentStorageService(baseDirectoryPath: '.'),
        );

        await tester.pumpWidget(
          AppStateScope(
            appState: appState,
            child: MaterialApp(
              theme: AppTheme.dark(),
              home: const MedicalScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Evaluación primaria XABCDE'), findsOneWidget);

        final firstCardDoc = db.listDocuments(sourceType: 'medical_card').first;
        await tester.pumpWidget(
          AppStateScope(
            appState: appState,
            child: MaterialApp(
              theme: AppTheme.dark(),
              home: DocumentViewerScreen(documentId: firstCardDoc.id),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('SEÑALES DE ALARMA'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('PASOS DE ACTUACIÓN'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('PASOS DE ACTUACIÓN'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('QUÉ NO HACER'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('QUÉ NO HACER'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
