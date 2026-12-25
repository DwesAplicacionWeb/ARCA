import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:refugio_offline/core/database/app_database.dart';
import 'package:refugio_offline/core/models/document_item.dart';
import 'package:refugio_offline/core/search/document_indexer.dart';
import 'package:refugio_offline/core/search/fts_search_service.dart';

void main() {
  group('DocumentIndexer', () {
    test('detecta correctamente PDFs escaneados sin capa de texto (needs_ocr)',
        () {
      expect(
        DocumentIndexer.detectNeedsOcr(pageCount: 10, totalUsefulChars: 0),
        isTrue,
      );
      expect(
        DocumentIndexer.detectNeedsOcr(pageCount: 10, totalUsefulChars: 150),
        isTrue,
      );
      expect(
        DocumentIndexer.detectNeedsOcr(pageCount: 10, totalUsefulChars: 500),
        isFalse,
      );
      expect(
        DocumentIndexer.detectNeedsOcr(pageCount: 0, totalUsefulChars: 0),
        isFalse,
      );
    });

    test('indexa un TXT de forma incremental y permite buscar su contenido',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('refugio_idx_');
      final db = AppDatabase.openInMemory(seedEssentialGuides: false);
      try {
        final txtPath = p.join(tempDir.path, 'manual_radio.txt');
        final longText = List<String>.generate(
          40,
          (i) =>
              'Párrafo $i: protocolo de comunicación por radio VHF en montaña sin cobertura.',
        ).join('\n');
        await File(txtPath).writeAsString(longText);

        final docId = db.insertDocument(
          title: 'Manual de radio',
          originalFilename: 'manual_radio.txt',
          format: DocumentFormat.txt,
          category: DocumentCategories.technical,
          filePath: txtPath,
          fileSize: await File(txtPath).length(),
        );

        final doc = db.getDocumentById(docId)!;
        final indexer = DocumentIndexer(db);
        final result = await indexer.indexDocument(doc);

        expect(result.needsOcr, isFalse);
        expect(result.chunkCount, greaterThanOrEqualTo(2));

        final fts = FtsSearchService(db);
        final hits = fts.searchSync('comunicacion VHF');
        expect(hits, isNotEmpty);
        expect(hits.first.documentId, docId);
        expect(hits.first.title, 'Manual de radio');
      } finally {
        db.close();
        await tempDir.delete(recursive: true);
      }
    });

    test('extrae texto limpio de HTML de EPUB omitiendo scripts y estilos', () {
      const html = '''
        <html>
          <head>
            <title>Título Ignorado</title>
            <style>body { color: red; }</style>
            <script>alert("no incluir");</script>
          </head>
          <body>
            <h1>Conservación de alimentos</h1>
            <p>Guardar en lugar fresco y seco.</p>
          </body>
        </html>
      ''';
      final parsed = DocumentIndexer.extractCleanHtmlText(
        html,
        fallbackTitle: 'Capítulo 1',
      );
      expect(parsed.title, 'Conservación de alimentos');
      expect(parsed.content, contains('fresco y seco'));
      expect(parsed.content, isNot(contains('alert')));
      expect(parsed.content, isNot(contains('color: red')));
    });
  });
}
