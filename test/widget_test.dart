import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:refugio_offline/app/app.dart';
import 'package:refugio_offline/app/app_state.dart';
import 'package:refugio_offline/core/database/app_database.dart';
import 'package:refugio_offline/core/storage/document_storage_service.dart';

void main() {
  testWidgets(
    'HomeScreen renderiza sin desbordamientos en pantalla pequeña (320x568)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase.openInMemory(seedEssentialGuides: true);
      final appState = AppState(
        database: db,
        storageService: DocumentStorageService(baseDirectoryPath: '.'),
      );
      addTearDown(db.close);

      await tester.pumpWidget(RefugioOfflineApp(appState: appState));
      await tester.pumpAndSettle();

      // Verifica que no hubo excepciones de layout / overflow.
      expect(tester.takeException(), isNull);

      // Verifica título, buscador global, emergencia y los 6 módulos principales.
      expect(find.text('ARCA'), findsOneWidget);
      expect(find.text('BUSCADOR GLOBAL SIN CONEXIÓN'), findsOneWidget);
      expect(find.text('EMERGENCIA'), findsOneWidget);
      expect(find.text('ENCICLOPEDIA'), findsOneWidget);
      expect(find.text('MAPAS'), findsOneWidget);
      expect(find.text('SUPERVIVENCIA'), findsOneWidget);
      expect(find.text('MEDICINA Y PRIMEROS AUXILIOS'), findsOneWidget);
      expect(find.text('BIBLIOTECA'), findsOneWidget);
      expect(find.text('HERRAMIENTAS'), findsOneWidget);
    },
  );
}
