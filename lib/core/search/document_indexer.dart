import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';
import 'package:xml/xml.dart';

import '../database/app_database.dart';
import '../models/document_item.dart';

/// Resultado del proceso de indexación de un documento.
class IndexingResult {
  const IndexingResult({
    required this.pageCount,
    required this.chunkCount,
    required this.needsOcr,
  });

  final int pageCount;
  final int chunkCount;
  final bool needsOcr;
}

/// Callback opcional para mostrar progreso de indexación en pantalla.
typedef IndexingProgressCallback = void Function(int processed, int total);

/// Indexador incremental de documentos PDF, EPUB y TXT hacia SQLite FTS5.
class DocumentIndexer {
  DocumentIndexer(this._database);

  final AppDatabase _database;

  /// Umbral medio mínimo de caracteres por página para considerar que un PDF tiene capa de texto.
  static const double minCharsPerPdfPage = 20.0;

  /// Tamaño objetivo aproximado por fragmento de texto plano.
  static const int txtChunkSize = 1500;

  /// Tamaño de lote de escritura en SQLite para mantener bajo el uso de RAM.
  static const int batchSize = 20;

  /// Determina si un PDF parece escaneado (sin capa de texto usable).
  static bool detectNeedsOcr({
    required int pageCount,
    required int totalUsefulChars,
  }) {
    if (pageCount <= 0) return false;
    final average = totalUsefulChars / pageCount;
    return average < minCharsPerPdfPage;
  }

  /// Indexa (o reindexa) un documento según su formato.
  Future<IndexingResult> indexDocument(
    DocumentItem document, {
    IndexingProgressCallback? onProgress,
  }) async {
    if (document.format == DocumentFormat.guide) {
      final chunks = _database.getChunksForDocument(document.id);
      return IndexingResult(
        pageCount: document.pageCount,
        chunkCount: chunks.length,
        needsOcr: false,
      );
    }

    _database.clearDocumentIndex(document.id);

    final result = switch (document.format) {
      DocumentFormat.txt => await _indexTxt(document, onProgress: onProgress),
      DocumentFormat.pdf => await _indexPdf(document, onProgress: onProgress),
      DocumentFormat.epub => await _indexEpub(document, onProgress: onProgress),
      DocumentFormat.guide => IndexingResult(
          pageCount: document.pageCount,
          chunkCount: 0,
          needsOcr: false,
        ),
    };

    _database.updateDocumentIndexMeta(
      documentId: document.id,
      pageCount: result.pageCount,
      needsOcr: result.needsOcr,
    );

    return result;
  }

  Future<IndexingResult> _indexTxt(
    DocumentItem document, {
    IndexingProgressCallback? onProgress,
  }) async {
    final file = File(document.filePath);
    if (!await file.exists()) {
      throw FileSystemException(
        'Archivo no encontrado para indexar.',
        document.filePath,
      );
    }

    final batch =
        <({int chunkIndex, int pageOrSection, String sectionTitle, String content})>[];
    final buffer = StringBuffer();
    var chunkIndex = 0;
    var sectionNumber = 1;

    Future<void> flushCurrentBuffer() async {
      final text = buffer.toString().trim();
      buffer.clear();
      if (text.isEmpty) return;

      batch.add((
        chunkIndex: chunkIndex,
        pageOrSection: sectionNumber,
        sectionTitle: 'Sección $sectionNumber',
        content: text,
      ));
      chunkIndex++;
      sectionNumber++;

      if (batch.length >= batchSize) {
        _database.insertChunksBatch(
          documentId: document.id,
          title: document.title,
          category: document.category,
          sourceType: document.sourceType,
          chunks: batch,
        );
        batch.clear();
        await Future<void>.delayed(Duration.zero);
      }
    }

    final stream = file
        .openRead()
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter());

    await for (final line in stream) {
      if (buffer.length > 0) {
        buffer.writeln();
      }
      buffer.write(line);

      if (buffer.length >= txtChunkSize) {
        await flushCurrentBuffer();
        onProgress?.call(sectionNumber - 1, sectionNumber);
      }
    }

    await flushCurrentBuffer();

    if (batch.isNotEmpty) {
      _database.insertChunksBatch(
        documentId: document.id,
        title: document.title,
        category: document.category,
        sourceType: document.sourceType,
        chunks: batch,
      );
      batch.clear();
    }

    final totalSections = sectionNumber - 1;
    onProgress?.call(totalSections, totalSections);
    return IndexingResult(
      pageCount: totalSections,
      chunkCount: chunkIndex,
      needsOcr: false,
    );
  }

  Future<IndexingResult> _indexPdf(
    DocumentItem document, {
    IndexingProgressCallback? onProgress,
  }) async {
    final pdfDoc = await PdfDocument.openFile(document.filePath);
    try {
      final pageCount = pdfDoc.pages.length;
      final batch = <({
        int chunkIndex,
        int pageOrSection,
        String sectionTitle,
        String content,
      })>[];
      var chunkIndex = 0;
      var totalUsefulChars = 0;

      for (var i = 0; i < pageCount; i++) {
        final pageNumber = i + 1;
        final page = pdfDoc.pages[i];
        final rawText = await page.loadText();
        final normalized = _normalizeWhitespace(rawText?.fullText ?? '');
        totalUsefulChars += normalized.replaceAll(RegExp(r'\s+'), '').length;

        if (normalized.isNotEmpty) {
          batch.add((
            chunkIndex: chunkIndex,
            pageOrSection: pageNumber,
            sectionTitle: 'Página $pageNumber',
            content: normalized,
          ));
          chunkIndex++;
        }

        if (batch.length >= batchSize) {
          _database.insertChunksBatch(
            documentId: document.id,
            title: document.title,
            category: document.category,
            sourceType: document.sourceType,
            chunks: batch,
          );
          batch.clear();
        }

        onProgress?.call(pageNumber, pageCount);
        await Future<void>.delayed(Duration.zero);
      }

      if (batch.isNotEmpty) {
        _database.insertChunksBatch(
          documentId: document.id,
          title: document.title,
          category: document.category,
          sourceType: document.sourceType,
          chunks: batch,
        );
        batch.clear();
      }

      final needsOcr = detectNeedsOcr(
        pageCount: pageCount,
        totalUsefulChars: totalUsefulChars,
      );

      return IndexingResult(
        pageCount: pageCount,
        chunkCount: chunkIndex,
        needsOcr: needsOcr,
      );
    } finally {
      await pdfDoc.dispose();
    }
  }

  Future<IndexingResult> _indexEpub(
    DocumentItem document, {
    IndexingProgressCallback? onProgress,
  }) async {
    final chapters = await readEpubChapters(document.filePath);
    final totalChapters = chapters.length;
    final batch =
        <({int chunkIndex, int pageOrSection, String sectionTitle, String content})>[];
    var chunkIndex = 0;

    for (var i = 0; i < totalChapters; i++) {
      final chapter = chapters[i];
      final chapterNumber = i + 1;
      if (chapter.content.isNotEmpty) {
        batch.add((
          chunkIndex: chunkIndex,
          pageOrSection: chapterNumber,
          sectionTitle: chapter.title,
          content: chapter.content,
        ));
        chunkIndex++;
      }

      if (batch.length >= batchSize) {
        _database.insertChunksBatch(
          documentId: document.id,
          title: document.title,
          category: document.category,
          sourceType: document.sourceType,
          chunks: batch,
        );
        batch.clear();
      }

      onProgress?.call(chapterNumber, totalChapters);
      await Future<void>.delayed(Duration.zero);
    }

    if (batch.isNotEmpty) {
      _database.insertChunksBatch(
        documentId: document.id,
        title: document.title,
        category: document.category,
        sourceType: document.sourceType,
        chunks: batch,
      );
    }

    return IndexingResult(
      pageCount: totalChapters,
      chunkCount: chunkIndex,
      needsOcr: false,
    );
  }

  /// Lee los capítulos de un archivo EPUB en orden de `spine` y devuelve texto limpio.
  static Future<List<({String title, String content})>> readEpubChapters(
    String filePath,
  ) async {
    final inputStream = InputFileStream(filePath);
    try {
      final archive = ZipDecoder().decodeStream(inputStream);
      final filesByPath = <String, ArchiveFile>{};
      for (final file in archive.files) {
        if (!file.isFile) continue;
        filesByPath[_normalizeZipPath(file.name)] = file;
      }

      final opfPath = _findOpfPath(filesByPath);
      if (opfPath == null) {
        throw const FormatException(
          'El archivo EPUB no contiene un manifiesto válido.',
        );
      }

      final opfFile = filesByPath[opfPath];
      if (opfFile == null) {
        throw const FormatException(
          'No se encontró el archivo OPF dentro del EPUB.',
        );
      }

      final opfXml = utf8.decode(
        _readArchiveFileBytes(opfFile),
        allowMalformed: true,
      );
      final opfDoc = XmlDocument.parse(opfXml);
      final opfDir = p.posix.dirname(opfPath);

      final manifest = <String, String>{};
      for (final item in opfDoc.findAllElements('item')) {
        final id = item.getAttribute('id');
        final href = item.getAttribute('href');
        final mediaType = item.getAttribute('media-type') ?? '';
        if (id != null &&
            href != null &&
            (mediaType.contains('html') ||
                href.toLowerCase().endsWith('.xhtml') ||
                href.toLowerCase().endsWith('.html') ||
                href.toLowerCase().endsWith('.htm'))) {
          manifest[id] = _resolveZipPath(opfDir, href);
        }
      }

      final chapterPaths = <String>[];
      for (final itemRef in opfDoc.findAllElements('itemref')) {
        final idRef = itemRef.getAttribute('idref');
        final resolved = idRef != null ? manifest[idRef] : null;
        if (resolved != null && filesByPath.containsKey(resolved)) {
          chapterPaths.add(resolved);
        }
      }

      if (chapterPaths.isEmpty) {
        chapterPaths.addAll(
          manifest.values.where(filesByPath.containsKey),
        );
      }

      final chapters = <({String title, String content})>[];
      for (var i = 0; i < chapterPaths.length; i++) {
        final chapterFile = filesByPath[chapterPaths[i]]!;
        final rawHtml = utf8.decode(
          _readArchiveFileBytes(chapterFile),
          allowMalformed: true,
        );
        final parsed = extractCleanHtmlText(
          rawHtml,
          fallbackTitle: 'Capítulo ${i + 1}',
        );
        if (parsed.content.isNotEmpty) {
          chapters.add(parsed);
        }
      }
      return chapters;
    } finally {
      await inputStream.close();
    }
  }

  /// Extrae título y texto legible de un documento XHTML/HTML eliminando scripts y estilos.
  static ({String title, String content}) extractCleanHtmlText(
    String rawHtml, {
    required String fallbackTitle,
  }) {
    final doc = html_parser.parse(rawHtml);
    for (final tag in doc.querySelectorAll('script, style, noscript')) {
      tag.remove();
    }

    final heading = (doc.querySelector('h1') ??
            doc.querySelector('h2') ??
            doc.querySelector('title'))
        ?.text
        .trim() ??
        '';
    final title = heading.isNotEmpty ? heading : fallbackTitle;
    final bodyText = doc.body?.text ?? doc.documentElement?.text ?? '';
    final content = _normalizeWhitespace(bodyText);

    return (title: title, content: content);
  }

  static String? _findOpfPath(Map<String, ArchiveFile> filesByPath) {
    final container = filesByPath['META-INF/container.xml'];
    if (container != null) {
      final xmlText = utf8.decode(
        _readArchiveFileBytes(container),
        allowMalformed: true,
      );
      final doc = XmlDocument.parse(xmlText);
      final rootfile = doc.findAllElements('rootfile').firstOrNull;
      final fullPath = rootfile?.getAttribute('full-path');
      if (fullPath != null && fullPath.isNotEmpty) {
        return _normalizeZipPath(fullPath);
      }
    }

    for (final key in filesByPath.keys) {
      if (key.toLowerCase().endsWith('.opf')) return key;
    }
    return null;
  }

  static List<int> _readArchiveFileBytes(ArchiveFile file) {
    return file.content;
  }

  static String _normalizeZipPath(String rawPath) {
    return p.posix.normalize(rawPath.replaceAll('\\', '/')).replaceFirst(
          RegExp(r'^/+'),
          '',
        );
  }

  static String _resolveZipPath(String baseDir, String href) {
    final decoded = Uri.decodeComponent(href.split('#').first);
    final combined = baseDir == '.' ? decoded : p.posix.join(baseDir, decoded);
    return _normalizeZipPath(combined);
  }

  static String _normalizeWhitespace(String input) {
    return input
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }
}
