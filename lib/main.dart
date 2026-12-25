import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

import 'app/app.dart';
import 'app/app_state.dart';
import 'core/database/app_database.dart';
import 'core/storage/document_storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Limita la caché de imágenes en memoria para dispositivos antiguos (2 GB RAM).
  PaintingBinding.instance.imageCache
    ..maximumSize = 50
    ..maximumSizeBytes = 24 * 1024 * 1024;

  // Inicialización del motor PDFium antes de abrir o indexar documentos PDF.
  await pdfrxFlutterInitialize();

  final supportDir = await getApplicationSupportDirectory();
  final database = AppDatabase.openAtPath(
    AppDatabase.defaultDbPath(supportDir.path),
  );
  final storageService = DocumentStorageService(
    baseDirectoryPath: supportDir.path,
  );
  await storageService.ensureDocumentsDirectory();

  final appState = AppState(
    database: database,
    storageService: storageService,
  );

  runApp(RefugioOfflineApp(appState: appState));
}
