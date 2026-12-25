import 'package:flutter_test/flutter_test.dart';
import 'package:refugio_offline/core/database/app_database.dart';
import 'package:refugio_offline/core/models/search_result.dart';
import 'package:refugio_offline/core/models/tools_models.dart';
import 'package:refugio_offline/core/search/fts_search_service.dart';
import 'package:refugio_offline/core/search/search_engine.dart';
import 'package:refugio_offline/core/tools/notes_search_provider.dart';
import 'package:refugio_offline/core/tools/unit_converter.dart';

void main() {
  group('Herramientas offline y Despensa (Fase 5)', () {
    test('UnitConverter convierte distancias, temperaturas, pesos y volúmenes',
        () {
      expect(
        UnitConverter.convert(
          category: ConverterCategory.distance,
          value: 1,
          from: 'km',
          to: 'm',
        ),
        closeTo(1000, 0.001),
      );
      expect(
        UnitConverter.convert(
          category: ConverterCategory.temperature,
          value: 0,
          from: '°C',
          to: '°F',
        ),
        closeTo(32, 0.001),
      );
      expect(
        UnitConverter.convert(
          category: ConverterCategory.weight,
          value: 1,
          from: 'kg',
          to: 'lb',
        ),
        closeTo(2.20462, 0.001),
      );
      expect(
        UnitConverter.convert(
          category: ConverterCategory.volume,
          value: 2,
          from: 'L',
          to: 'ml',
        ),
        closeTo(2000, 0.001),
      );
    });

    test('notas locales se indexan en FTS5 y aparecen en el buscador global',
        () async {
      final db = AppDatabase.openInMemory(seedEssentialGuides: true);
      try {
        final id = db.createNote(
          title: 'Teléfonos de contacto',
          body: 'Punto de encuentro en la plaza mayor cerca del polideportivo.',
          category: 'General',
        );
        expect(db.listNotes().length, 1);

        final engine = GlobalSearchEngine(
          providers: <SearchProvider>[
            FtsSearchService(db),
            NotesSearchProvider(db),
          ],
        );
        final results = await engine.search('polideportivo');
        expect(results, isNotEmpty);
        expect(results.first.sourceKind, SearchSourceKind.notes);
        expect(results.first.documentId, id);

        db.deleteNote(id);
        final afterDelete = await engine.search('polideportivo');
        expect(afterDelete, isEmpty);
      } finally {
        db.close();
      }
    });

    test('despensa ordena en FEFO, detecta caducidad y stock bajo', () {
      final db = AppDatabase.openInMemory(seedEssentialGuides: false);
      try {
        final today = DateTime(2026, 12, 24);
        db.addPantryItem(
          name: 'Conservas lejanas',
          category: PantryCategories.food,
          quantity: 10,
          unit: 'ud',
          expirationDate: DateTime(2028, 1, 1),
        );
        db.addPantryItem(
          name: 'Leche caducada',
          category: PantryCategories.food,
          quantity: 1,
          unit: 'L',
          minStock: 4,
          expirationDate: DateTime(2026, 12, 1),
        );
        db.addPantryItem(
          name: 'Agua pronta',
          category: PantryCategories.water,
          quantity: 12,
          unit: 'L',
          expirationDate: DateTime(2027, 1, 10),
        );

        final items = db.listPantryItems();
        expect(items.first.name, 'Leche caducada');
        expect(items.first.getExpirationStatus(today), ExpirationStatus.expired);
        expect(items.first.isLowStock, isTrue);

        expect(items[1].name, 'Agua pronta');
        expect(
          items[1].getExpirationStatus(today),
          ExpirationStatus.expiringSoon,
        );

        expect(items[2].name, 'Conservas lejanas');
        expect(items[2].getExpirationStatus(today), ExpirationStatus.ok);

        // Checklists sembradas por defecto.
        expect(db.listPrepChecklist(PrepListNames.kit72h), isNotEmpty);
        expect(db.listPrepChecklist(PrepListNames.blackout), isNotEmpty);
      } finally {
        db.close();
      }
    });
  });
}
