import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:refugio_offline/app/app_state.dart';
import 'package:refugio_offline/core/database/app_database.dart';
import 'package:refugio_offline/core/downloads/manifest_parser.dart';
import 'package:refugio_offline/core/models/document_item.dart';
import 'package:refugio_offline/core/models/search_result.dart';
import 'package:refugio_offline/core/search/document_indexer.dart';
import 'package:refugio_offline/core/storage/document_storage_service.dart';
import 'package:refugio_offline/core/storage/storage_metrics_service.dart';
import 'package:refugio_offline/features/emergency/emergency_screen.dart';
import 'package:refugio_offline/features/encyclopedia/encyclopedia_screen.dart';
import 'package:refugio_offline/features/home/home_screen.dart';
import 'package:refugio_offline/features/library/library_screen.dart';
import 'package:refugio_offline/features/maps/maps_screen.dart';
import 'package:refugio_offline/features/medical/medical_screen.dart';
import 'package:refugio_offline/features/packages/packages_screen.dart';
import 'package:refugio_offline/features/prepper/pantry_screen.dart';
import 'package:refugio_offline/features/search/global_search_screen.dart';
import 'package:refugio_offline/features/settings/settings_screen.dart';
import 'package:refugio_offline/features/settings/storage_screen.dart';
import 'package:refugio_offline/features/survival/survival_screen.dart';
import 'package:refugio_offline/features/tools/tools_screen.dart';
import 'package:refugio_offline/shared/theme/app_theme.dart';

Widget _wrapForTest(AppState appState, Widget child) {
  return AppStateScope(
    appState: appState,
    child: MaterialApp(
      theme: AppTheme.light(),
      home: child,
    ),
  );
}

void main() {
  group('Fase 6 - Pruebas funcionales exhaustivas de núcleo', () {
    late Directory tempDir;
    late AppDatabase db;
    late DocumentStorageService storage;
    late StorageMetricsService metrics;
    late AppState appState;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('refugio_f6_');
      db = AppDatabase.openAtPath(AppDatabase.defaultDbPath(tempDir.path));
      storage = DocumentStorageService(baseDirectoryPath: tempDir.path);
      await storage.ensureDocumentsDirectory();
      metrics = StorageMetricsService(
        baseDirectoryPath: tempDir.path,
        diskSpaceOverride: () async => (
          totalBytes: 2 * 1024 * 1024 * 1024,
          availableBytes: 512 * 1024 * 1024,
        ),
      );
      appState = AppState(
        database: db,
        storageService: storage,
        storageMetrics: metrics,
      );
    });

    tearDown(() async {
      db.close();
      await tempDir.delete(recursive: true);
    });

    test('instalación limpia migra a esquema v6 y siembra guías, tarjetas y checklists',
        () {
      final version = db.rawDb.select('PRAGMA user_version;').first.values.first;
      expect(version, 6);
      expect(db.listDocuments(sourceType: 'essential').length, 11);
      expect(db.listDocuments(sourceType: 'medical_card').length, 11);
      expect(db.listPrepChecklist('Mochila 72 h'), isNotEmpty);
      expect(db.listPrepChecklist('Kit de apagón'), isNotEmpty);
      expect(db.getStats().indexedChunks, greaterThan(0));
    });

    test(
        'importa múltiples documentos TXT, evita duplicados SHA-256 y busca en todos',
        () async {
      final src1 = p.join(tempDir.path, 'guia_electricidad.txt');
      final src2 = p.join(tempDir.path, 'guia_huerto.txt');
      await File(src1).writeAsString(
        'Revisión de fusibles, panel solar doméstico y batería de ciclo profundo.',
      );
      await File(src2).writeAsString(
        'Cultivo de legumbres, conservación en tarros y riego por goteo sin bomba eléctrica.',
      );

      final out1 = await appState.importDocumentFromPath(
        sourcePath: src1,
        originalFilename: 'guia_electricidad.txt',
        category: DocumentCategories.technical,
      );
      expect(out1.success, isTrue);

      // Duplicado exacto
      final dup = await appState.importDocumentFromPath(
        sourcePath: src1,
        originalFilename: 'copia_electricidad.txt',
        category: DocumentCategories.technical,
      );
      expect(dup.success, isFalse);
      expect(dup.isDuplicate, isTrue);

      final out2 = await appState.importDocumentFromPath(
        sourcePath: src2,
        originalFilename: 'guia_huerto.txt',
        category: DocumentCategories.survival,
      );
      expect(out2.success, isTrue);

      // Búsqueda tolerante a tildes en ambos documentos + notas locales
      appState.createNote(
        title: 'Nota energía',
        body: 'Comprobar la batería portátil cada tres meses.',
      );

      final hits = await appState.searchGlobal('bateria');
      expect(hits.length, greaterThanOrEqualTo(2));
      expect(hits.any((r) => r.sourceKind == SearchSourceKind.user), isTrue);
      expect(hits.any((r) => r.sourceKind == SearchSourceKind.notes), isTrue);

      // Eliminar documento borra también del índice FTS5 y del disco
      final savedPath = out1.document!.filePath;
      expect(File(savedPath).existsSync(), isTrue);
      await appState.deleteDocument(out1.document!);
      expect(File(savedPath).existsSync(), isFalse);
      final afterDelete = await appState.searchGlobal('fusibles');
      expect(afterDelete, isEmpty);
    });

    test('rechaza archivos vacíos, formatos no soportados y EPUB corruptos',
        () async {
      final emptyTxt = p.join(tempDir.path, 'vacio.txt');
      await File(emptyTxt).writeAsString('');
      final emptyRes = await appState.importDocumentFromPath(
        sourcePath: emptyTxt,
        originalFilename: 'vacio.txt',
        category: DocumentCategories.general,
      );
      expect(emptyRes.success, isFalse);

      final badExt = p.join(tempDir.path, 'ejecutable.exe');
      await File(badExt).writeAsBytes(const <int>[1, 2, 3, 4]);
      final extRes = await appState.importDocumentFromPath(
        sourcePath: badExt,
        originalFilename: 'ejecutable.exe',
        category: DocumentCategories.general,
      );
      expect(extRes.success, isFalse);
      expect(extRes.message, contains('no soportado'));

      final corruptEpub = p.join(tempDir.path, 'corrupto.epub');
      await File(corruptEpub).writeAsString('esto no es un archivo zip');
      final epubRes = await appState.importDocumentFromPath(
        sourcePath: corruptEpub,
        originalFilename: 'corrupto.epub',
        category: DocumentCategories.general,
      );
      expect(epubRes.success, isFalse);

      // Manifiesto JSON corrupto
      expect(
        () => ManifestParser.parseJson('{invalido'),
        throwsA(isA<ManifestValidationException>()),
      );
    });

    test('reconstrucción de índices funciona tras eliminar entrada FTS5',
        () async {
      final filePath = p.join(tempDir.path, 'reindex.txt');
      await File(filePath)
          .writeAsString('Protocolo de filtrado con membrana de zirconio.');
      final imported = await appState.importDocumentFromPath(
        sourcePath: filePath,
        originalFilename: 'reindex.txt',
        category: DocumentCategories.water,
      );
      expect(imported.success, isTrue);

      db.clearDocumentIndex(imported.document!.id);
      expect(await appState.searchGlobal('zirconio'), isEmpty);

      final reindexed = await appState.rebuildUserIndexes();
      expect(reindexed, 1);
      final found = await appState.searchGlobal('zirconio');
      expect(found, isNotEmpty);
    });

    test('detección de PDF escaneado (sin texto) funciona correctamente', () {
      expect(
        DocumentIndexer.detectNeedsOcr(pageCount: 5, totalUsefulChars: 0),
        isTrue,
      );
      expect(
        DocumentIndexer.detectNeedsOcr(pageCount: 5, totalUsefulChars: 200),
        isFalse,
      );
    });
  });

  group('Fase 6 - Auditoría de pantallas pequeñas (320x568) sin overflow', () {
    late AppDatabase db;
    late AppState appState;

    setUp(() {
      db = AppDatabase.openInMemory(seedEssentialGuides: true);
      appState = AppState(
        database: db,
        storageService: DocumentStorageService(baseDirectoryPath: '.'),
      );
    });

    tearDown(() {
      db.close();
    });

    Future<void> pumpSmallScreen(WidgetTester tester, Widget screen) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(_wrapForTest(appState, screen));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    testWidgets('HomeScreen', (t) => pumpSmallScreen(t, const HomeScreen()));
    testWidgets(
      'GlobalSearchScreen con resultados',
      (t) => pumpSmallScreen(t, const GlobalSearchScreen(initialQuery: 'agua')),
    );
    testWidgets(
      'LibraryScreen',
      (t) => pumpSmallScreen(t, const LibraryScreen()),
    );
    testWidgets(
      'SurvivalScreen',
      (t) => pumpSmallScreen(t, const SurvivalScreen()),
    );
    testWidgets(
      'MedicalScreen',
      (t) => pumpSmallScreen(t, const MedicalScreen()),
    );
    testWidgets(
      'EmergencyScreen',
      (t) => pumpSmallScreen(t, const EmergencyScreen()),
    );
    testWidgets(
      'EncyclopediaScreen',
      (t) => pumpSmallScreen(t, const EncyclopediaScreen()),
    );
    testWidgets('MapsScreen', (t) => pumpSmallScreen(t, const MapsScreen()));
    testWidgets('ToolsScreen', (t) => pumpSmallScreen(t, const ToolsScreen()));
    testWidgets('PantryScreen', (t) => pumpSmallScreen(t, const PantryScreen()));
    testWidgets(
      'PackagesScreen',
      (t) => pumpSmallScreen(t, const PackagesScreen()),
    );
    testWidgets(
      'StorageScreen',
      (t) async {
        t.view.physicalSize = const Size(320, 568);
        t.view.devicePixelRatio = 1.0;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        await t.pumpWidget(_wrapForTest(appState, const StorageScreen()));
        await t.pump(const Duration(milliseconds: 200));
        expect(t.takeException(), isNull);
      },
    );
    testWidgets(
      'SettingsScreen',
      (t) => pumpSmallScreen(t, const SettingsScreen()),
    );
  });
}
