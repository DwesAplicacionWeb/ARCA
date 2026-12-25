import 'package:material_ui/material_ui.dart';

import '../core/database/app_database.dart';
import '../core/downloads/download_manager.dart';
import '../core/downloads/manifest_parser.dart';
import '../core/maps/gpx_parser_service.dart';
import '../core/maps/offline_location_service.dart';
import '../core/maps/spain_regions.dart';
import '../core/models/collection_item.dart';
import '../core/models/document_item.dart';
import '../core/models/map_models.dart';
import '../core/models/package_item.dart';
import '../core/models/search_history_entry.dart';
import '../core/models/search_result.dart';
import '../core/models/tools_models.dart';
import '../core/models/zim_models.dart';
import '../core/search/document_indexer.dart';
import '../core/search/fts_search_service.dart';
import '../core/search/search_engine.dart';
import '../core/storage/document_storage_service.dart';
import '../core/storage/storage_metrics_service.dart';
import '../core/tools/notes_search_provider.dart';
import '../core/updates/app_update_service.dart';
import '../core/zim/zim_search_provider.dart';
import '../core/zim/zim_service.dart';

/// Resultado de intentar importar un archivo desde el selector SAF.
class ImportOutcome {
  const ImportOutcome({
    required this.success,
    required this.message,
    this.document,
    this.isDuplicate = false,
  });

  final bool success;
  final String message;
  final DocumentItem? document;
  final bool isDuplicate;
}

/// Estado global de la aplicación para la Fase 1 (sin dependencias externas pesadas).
class AppState extends ChangeNotifier {
  AppState({
    required this.database,
    required this.storageService,
    StorageMetricsService? storageMetrics,
    DownloadManager? downloadManager,
    ZimService? zimService,
    OfflineLocationService? locationService,
    AppUpdateService? updateService,
    DocumentIndexer? indexer,
    GlobalSearchEngine? searchEngine,
  })  : storageMetrics = storageMetrics ??
            StorageMetricsService(
              baseDirectoryPath: storageService.baseDirectoryPath,
            ),
        zimService = zimService ?? const ZimService(),
        locationService = locationService ?? const OfflineLocationService(),
        updateService = updateService ?? const AppUpdateService(),
        indexer = indexer ?? DocumentIndexer(database),
        searchEngine = searchEngine ??
            GlobalSearchEngine(
              providers: <SearchProvider>[
                FtsSearchService(database),
                NotesSearchProvider(database),
                ZimSearchProvider(
                  database: database,
                  zimService: zimService ?? const ZimService(),
                ),
              ],
            ) {
    this.downloadManager = downloadManager ??
        DownloadManager(
          database: database,
          storageMetrics: this.storageMetrics,
        );
    _loadSettings();
  }

  final AppDatabase database;
  final DocumentStorageService storageService;
  final StorageMetricsService storageMetrics;
  late final DownloadManager downloadManager;
  final ZimService zimService;
  final OfflineLocationService locationService;
  final AppUpdateService updateService;
  final DocumentIndexer indexer;
  final GlobalSearchEngine searchEngine;

  static const String _keyThemeMode = 'theme_mode';
  static const String _keyReaderFontScale = 'reader_font_scale';
  static const String _keyManifestUrl = 'manifest_url';
  static const String _keyGithubRepo = 'github_repo';
  static const String _keyAutoCheckUpdates = 'auto_check_updates';

  ThemeMode _themeMode = ThemeMode.dark;
  double _readerFontScale = 1.0;

  bool _isBusy = false;
  String _busyMessage = '';

  ThemeMode get themeMode => _themeMode;
  double get readerFontScale => _readerFontScale;
  bool get isBusy => _isBusy;
  String get busyMessage => _busyMessage;

  void _loadSettings() {
    final rawTheme = database.getSetting(_keyThemeMode);
    _themeMode = switch (rawTheme) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };

    final rawScale = database.getSetting(_keyReaderFontScale);
    final parsedScale = double.tryParse(rawScale ?? '');
    if (parsedScale != null) {
      _readerFontScale = parsedScale.clamp(0.85, 1.6);
    }
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    final serialized = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    database.setSetting(_keyThemeMode, serialized);
    notifyListeners();
  }

  void setReaderFontScale(double scale) {
    _readerFontScale = scale.clamp(0.85, 1.6);
    database.setSetting(_keyReaderFontScale, _readerFontScale.toStringAsFixed(2));
    notifyListeners();
  }

  DatabaseStats getStats() => database.getStats();

  List<DocumentItem> listDocuments({
    String? category,
    List<String>? categories,
    String? sourceType,
    bool favoritesOnly = false,
    int? collectionId,
    String? query,
  }) {
    return database.listDocuments(
      category: category,
      categories: categories,
      sourceType: sourceType,
      favoritesOnly: favoritesOnly,
      collectionId: collectionId,
      query: query,
    );
  }

  DocumentItem? getDocumentById(int id) => database.getDocumentById(id);

  List<DocumentChunk> getChunksForDocument(int documentId) {
    return database.getChunksForDocument(documentId);
  }

  List<CollectionItem> listCollections() => database.listCollections();

  Set<int> getCollectionIdsForDocument(int documentId) {
    return database.getCollectionIdsForDocument(documentId);
  }

  void createCollection(String name) {
    database.createCollection(name);
    notifyListeners();
  }

  void deleteCollection(int id) {
    database.deleteCollection(id);
    notifyListeners();
  }

  void setDocumentCollections(int documentId, Set<int> collectionIds) {
    database.setDocumentCollections(documentId, collectionIds);
    notifyListeners();
  }

  void toggleFavorite(DocumentItem document) {
    database.setDocumentFavorite(document.id, !document.isFavorite);
    notifyListeners();
  }

  void renameDocument(int documentId, String newTitle) {
    database.renameDocument(documentId, newTitle);
    notifyListeners();
  }

  void updateDocumentCategory(int documentId, String newCategory) {
    database.updateDocumentCategory(documentId, newCategory);
    notifyListeners();
  }

  void markDocumentOpened(int documentId, {String? lastPosition}) {
    database.markDocumentOpened(documentId, lastPosition: lastPosition);
  }

  Future<void> deleteDocument(DocumentItem document) async {
    if (document.isEssential) return;
    await storageService.deleteManagedFile(document.filePath);
    database.deleteDocument(document.id);
    notifyListeners();
  }

  Future<List<SearchResult>> searchGlobal(
    String query, {
    String? categoryFilter,
    SearchSourceKind? sourceFilter,
    bool recordHistory = true,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <SearchResult>[];
    if (recordHistory) {
      database.recordSearchHistory(trimmed, categoryFilter: categoryFilter);
    }
    return searchEngine.search(
      trimmed,
      categoryFilter: categoryFilter,
      sourceFilter: sourceFilter,
    );
  }

  List<SearchHistoryEntry> getSearchHistory() => database.getSearchHistory();

  void clearSearchHistory() {
    database.clearSearchHistory();
    notifyListeners();
  }

  // --- Paquetes y almacenamiento (Fase 2) ---

  String get manifestUrl => database.getSetting(_keyManifestUrl) ?? '';

  void setManifestUrl(String url) {
    database.setSetting(_keyManifestUrl, url.trim());
    notifyListeners();
  }

  List<PackageItem> listPackages({
    String? category,
    bool installedOnly = false,
  }) {
    return database.listPackages(
      category: category,
      installedOnly: installedOnly,
    );
  }

  Future<PackageManifest> refreshManifestFromUrl(String url) async {
    setManifestUrl(url);
    final manifest = await downloadManager.fetchRemoteManifest(url);
    notifyListeners();
    return manifest;
  }

  Future<PackageManifest> importManifestFromFile(String filePath) async {
    final manifest = await downloadManager.importLocalManifest(filePath);
    notifyListeners();
    return manifest;
  }

  Future<PackageItem> startOrResumePackageDownload(String packageId) async {
    final result = await downloadManager.startOrResumeDownload(
      packageId,
      onProgress: (_) => notifyListeners(),
    );
    notifyListeners();
    return result;
  }

  void pausePackageDownload(String packageId) {
    downloadManager.pauseDownload(packageId);
    notifyListeners();
  }

  Future<void> cancelIncompletePackageDownload(String packageId) async {
    await downloadManager.cancelAndDeleteIncomplete(packageId);
    notifyListeners();
  }

  Future<void> uninstallPackage(String packageId) async {
    await downloadManager.uninstallPackage(packageId);
    notifyListeners();
  }

  Future<PackageItem> importExternalPackage({
    required String sourcePath,
    required String originalFilename,
    required String category,
  }) async {
    final item = await downloadManager.importExternalPackageFile(
      sourcePath: sourcePath,
      originalFilename: originalFilename,
      category: category,
    );
    notifyListeners();
    return item;
  }

  Future<StorageBreakdown> getStorageBreakdown() {
    return storageMetrics.computeBreakdown();
  }

  Future<int> clearTemporaryFiles() async {
    final freed = await storageMetrics.clearTempFiles();
    notifyListeners();
    return freed;
  }

  // --- Enciclopedia ZIM (Fase 3) ---

  List<ZimArchiveItem> listZimArchives() => database.listZimArchives();

  List<ZimBookmarkItem> listZimBookmarks() => database.listZimBookmarks();

  List<ZimHistoryItem> listZimHistory() => database.listZimHistory();

  Future<ZimArchiveItem> addZimArchiveFromPath(String filePath) async {
    final meta = await zimService.openArchive(filePath);
    database.upsertZimArchive(meta);
    notifyListeners();
    return meta;
  }

  Future<void> removeZimArchive(String archiveId) async {
    await zimService.closeArchive(archiveId);
    database.deleteZimArchive(archiveId);
    notifyListeners();
  }

  Future<List<ZimSearchHit>> searchZimArchives(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <ZimSearchHit>[];
    final archives = database.listZimArchives();
    final hits = <ZimSearchHit>[];
    for (final archive in archives) {
      hits.addAll(
        await zimService.searchInArchive(archive: archive, query: trimmed),
      );
    }
    return hits;
  }

  Future<void> openZimArticle({
    required ZimArchiveItem archive,
    required String entryPath,
    required String title,
  }) async {
    database.recordZimHistory(
      archiveId: archive.id,
      entryPath: entryPath,
      title: title,
    );
    notifyListeners();
    final textZoom = (_readerFontScale * 100).round().clamp(70, 200);
    await zimService.openArticle(
      filePath: archive.filePath,
      entryPath: entryPath,
      title: title,
      textZoom: textZoom,
    );
  }

  void addZimBookmark({
    required String archiveId,
    required String entryPath,
    required String title,
  }) {
    database.addZimBookmark(
      archiveId: archiveId,
      entryPath: entryPath,
      title: title,
    );
    notifyListeners();
  }

  void removeZimBookmark(String archiveId, String entryPath) {
    database.removeZimBookmark(archiveId, entryPath);
    notifyListeners();
  }

  void clearZimHistory() {
    database.clearZimHistory();
    notifyListeners();
  }

  /// Abre un resultado ZIM desde el buscador global federado.
  Future<void> openZimSearchResult(SearchResult result) async {
    final ref = result.externalRef;
    if (ref == null || !ref.contains('|')) return;
    final sep = ref.indexOf('|');
    final archiveId = ref.substring(0, sep);
    final entryPath = ref.substring(sep + 1);
    final archive = database.getZimArchiveById(archiveId);
    if (archive == null) return;
    await openZimArticle(
      archive: archive,
      entryPath: entryPath,
      title: result.title,
    );
  }

  // --- Mapas offline, GPS y GPX (Fase 4) ---

  List<MapRegionItem> listMapRegions() => database.listMapRegions();

  List<MapFavoriteItem> listMapFavorites() => database.listMapFavorites();

  List<GpxTrackItem> listGpxTracks() => database.listGpxTracks();

  Future<MapRegionItem> addMapRegionFromFile({
    required String sourcePath,
    required String originalFilename,
    SpainRegionDef? regionHint,
    String sourceName = 'OpenStreetMap',
    String attribution = '© OpenStreetMap contributors',
  }) async {
    final pkg = await downloadManager.importExternalPackageFile(
      sourcePath: sourcePath,
      originalFilename: originalFilename,
      category: PackageCategories.maps,
      license: attribution,
    );
    final inferred = regionHint ?? matchSpainRegionFromFilename(originalFilename);
    final region = MapRegionItem(
      id: inferred?.id ?? pkg.id,
      name: inferred?.name ?? pkg.name,
      filePath: pkg.localPath!,
      fileSize: pkg.downloadSize,
      centerLat: inferred?.centerLat ?? 42.6954,
      centerLng: inferred?.centerLng ?? -1.6761,
      defaultZoom: inferred?.defaultZoom ?? 8.5,
      attribution: attribution,
      sourceName: sourceName,
      addedAt: DateTime.now(),
    );
    database.upsertMapRegion(region);
    notifyListeners();
    return region;
  }

  Future<void> removeMapRegion(String regionId) async {
    database.deleteMapRegion(regionId);
    notifyListeners();
  }

  void addMapFavorite({
    required String name,
    required double latitude,
    required double longitude,
    double? altitude,
    String note = '',
  }) {
    database.addMapFavorite(
      name: name,
      latitude: latitude,
      longitude: longitude,
      altitude: altitude,
      note: note,
    );
    notifyListeners();
  }

  void deleteMapFavorite(int id) {
    database.deleteMapFavorite(id);
    notifyListeners();
  }

  Future<GpxTrackItem> importGpxFile({
    required String sourcePath,
    required String originalFilename,
  }) async {
    final parsed = await GpxParserService.parseFile(
      sourcePath,
      fallbackName: originalFilename.replaceAll('.gpx', ''),
    );
    final id = database.upsertGpxTrack(
      name: parsed.name,
      filePath: sourcePath,
      pointCount: parsed.pointCount,
      distanceKm: parsed.distanceKm,
      startLat: parsed.startLat,
      startLng: parsed.startLng,
    );
    notifyListeners();
    return database.listGpxTracks().firstWhere((t) => t.id == id);
  }

  void deleteGpxTrack(int id) {
    database.deleteGpxTrack(id);
    notifyListeners();
  }

  // --- Notas locales (Fase 5) ---

  List<NoteItem> listNotes({String? query, bool favoritesOnly = false}) {
    return database.listNotes(query: query, favoritesOnly: favoritesOnly);
  }

  int createNote({
    required String title,
    required String body,
    String category = 'General',
  }) {
    final id = database.createNote(
      title: title,
      body: body,
      category: category,
    );
    notifyListeners();
    return id;
  }

  void updateNote({
    required int id,
    required String title,
    required String body,
    required String category,
  }) {
    database.updateNote(
      id: id,
      title: title,
      body: body,
      category: category,
    );
    notifyListeners();
  }

  void toggleNoteFavorite(NoteItem note) {
    database.setNoteFavorite(note.id, !note.isFavorite);
    notifyListeners();
  }

  void deleteNote(int id) {
    database.deleteNote(id);
    notifyListeners();
  }

  // --- Despensa y preparación / Prepper (Fase 5) ---

  static const String _keyHouseholdPersons = 'household_persons';

  int get householdPersons {
    final raw = database.getSetting(_keyHouseholdPersons);
    return (int.tryParse(raw ?? '') ?? 2).clamp(1, 20);
  }

  void setHouseholdPersons(int count) {
    database.setSetting(_keyHouseholdPersons, count.clamp(1, 20).toString());
    notifyListeners();
  }

  List<PantryItem> listPantryItems({String? category, String? location}) {
    return database.listPantryItems(category: category, location: location);
  }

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
    final id = database.addPantryItem(
      name: name,
      category: category,
      quantity: quantity,
      unit: unit,
      minStock: minStock,
      location: location,
      expirationDate: expirationDate,
      note: note,
    );
    notifyListeners();
    return id;
  }

  void adjustPantryQuantity(PantryItem item, double delta) {
    database.updatePantryQuantity(item.id, item.quantity + delta);
    notifyListeners();
  }

  void deletePantryItem(int id) {
    database.deletePantryItem(id);
    notifyListeners();
  }

  List<PrepChecklistItem> listPrepChecklist(String listName) {
    return database.listPrepChecklist(listName);
  }

  void addPrepChecklistItem(String listName, String label) {
    if (label.trim().isEmpty) return;
    database.addPrepChecklistItem(listName, label);
    notifyListeners();
  }

  void togglePrepChecklistItem(PrepChecklistItem item) {
    database.togglePrepChecklistItem(item.id, !item.checked);
    notifyListeners();
  }

  void deletePrepChecklistItem(int id) {
    database.deletePrepChecklistItem(id);
    notifyListeners();
  }

  // --- Actualizaciones desde GitHub Releases ---

  static const String defaultGithubRepo = 'DwesAplicacionWeb/ARCA';

  String get githubRepo =>
      database.getSetting(_keyGithubRepo) ?? defaultGithubRepo;

  bool get autoCheckUpdates {
    final raw = database.getSetting(_keyAutoCheckUpdates);
    return raw == null ? true : raw == '1';
  }

  void setGithubRepo(String repo) {
    database.setSetting(_keyGithubRepo, repo.trim());
    notifyListeners();
  }

  void setAutoCheckUpdates(bool enabled) {
    database.setSetting(_keyAutoCheckUpdates, enabled ? '1' : '0');
    notifyListeners();
  }

  Future<AppUpdateInfo?> checkForAppUpdate() {
    if (!AppUpdateService.isValidRepo(githubRepo)) {
      return Future<AppUpdateInfo?>.value(null);
    }
    return updateService.checkLatestRelease(githubRepo);
  }

  /// Importa un documento local, evita duplicados por SHA-256 y lo indexa en FTS5.
  Future<ImportOutcome> importDocumentFromPath({
    required String sourcePath,
    required String originalFilename,
    required String category,
  }) async {
    _setBusy(true, 'Validando archivo…');
    try {
      final inspected = await storageService.inspectSourceFile(
        sourcePath,
        originalFilename,
      );

      final existing = database.findDocumentBySha256(inspected.sha256Hex);
      if (existing != null) {
        return ImportOutcome(
          success: false,
          isDuplicate: true,
          document: existing,
          message: 'Este documento ya existe en la biblioteca: "${existing.title}".',
        );
      }

      _setBusy(true, 'Copiando al almacenamiento local…');
      final stored = await storageService.copyIntoManagedStorage(
        sourcePath: sourcePath,
        originalFilename: originalFilename,
        format: inspected.format,
        fileSize: inspected.fileSize,
        sha256Hex: inspected.sha256Hex,
      );

      final displayTitle = _deriveTitleFromFilename(originalFilename);
      final docId = database.insertDocument(
        title: displayTitle,
        originalFilename: originalFilename,
        format: stored.format,
        category: category,
        filePath: stored.storedPath,
        fileSize: stored.fileSize,
        sha256: stored.sha256Hex,
        sourceType: 'user',
      );
      final doc = database.getDocumentById(docId)!;

      _setBusy(true, 'Indexando contenido…');
      final indexResult = await indexer.indexDocument(
        doc,
        onProgress: (processed, total) {
          if (total > 0) {
            _setBusy(
              true,
              'Indexando $processed de $total…',
            );
          }
        },
      );

      final updatedDoc = database.getDocumentById(docId)!;
      notifyListeners();

      if (indexResult.needsOcr) {
        return ImportOutcome(
          success: true,
          document: updatedDoc,
          message:
              'Documento importado. Se detectó que parece escaneado y necesita OCR para poder buscar en su texto.',
        );
      }

      return ImportOutcome(
        success: true,
        document: updatedDoc,
        message: 'Documento importado e indexado correctamente.',
      );
    } on StorageValidationException catch (e) {
      return ImportOutcome(success: false, message: e.message);
    } catch (e) {
      return ImportOutcome(
        success: false,
        message: 'No se pudo importar el documento: $e',
      );
    } finally {
      _setBusy(false, '');
    }
  }

  /// Reconstruye el índice FTS5 de todos los documentos importados por el usuario.
  Future<int> rebuildUserIndexes() async {
    final userDocs = database.listDocuments(sourceType: 'user');
    var reindexed = 0;
    _setBusy(true, 'Reconstruyendo índices…');
    try {
      for (var i = 0; i < userDocs.length; i++) {
        final doc = userDocs[i];
        _setBusy(true, 'Indexando ${i + 1} de ${userDocs.length}: ${doc.title}');
        await indexer.indexDocument(doc);
        reindexed++;
      }
      notifyListeners();
      return reindexed;
    } finally {
      _setBusy(false, '');
    }
  }

  void _setBusy(bool value, String message) {
    _isBusy = value;
    _busyMessage = message;
    notifyListeners();
  }

  static String _deriveTitleFromFilename(String filename) {
    final dot = filename.lastIndexOf('.');
    final base = dot > 0 ? filename.substring(0, dot) : filename;
    final clean = base.replaceAll(RegExp(r'[_\-]+'), ' ').trim();
    return clean.isEmpty ? filename : clean;
  }
}

/// Acceso heredado ligero a [AppState] sin añadir dependencias de estado externas.
class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({
    super.key,
    required AppState appState,
    required super.child,
  }) : super(notifier: appState);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'AppStateScope no encontrado en el árbol de widgets.');
    return scope!.notifier!;
  }
}
