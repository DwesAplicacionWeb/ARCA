import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import '../storage/document_storage_service.dart';
import '../storage/storage_metrics_service.dart';

/// Entrada remota del catálogo público OPDS v2 de Kiwix (`library.kiwix.org`).
class KiwixCatalogEntry {
  const KiwixCatalogEntry({
    required this.id,
    required this.title,
    required this.summary,
    required this.language,
    required this.name,
    required this.flavour,
    required this.category,
    required this.articleCount,
    required this.mediaCount,
    required this.updatedDate,
    required this.author,
    required this.downloadUrl,
    required this.sizeBytes,
  });

  final String id;
  final String title;
  final String summary;
  final String language;
  final String name;

  /// Variante del ZIM: `nopic` (sin imágenes), `mini`, `maxi` o vacío.
  final String flavour;
  final String category;
  final int articleCount;
  final int mediaCount;
  final String updatedDate;
  final String author;
  final String downloadUrl;
  final int sizeBytes;

  bool get isLightweight =>
      flavour == 'nopic' || flavour == 'mini' || sizeBytes < 200 * 1024 * 1024;
}

/// Callback de progreso al descargar un `.zim` desde Kiwix.
typedef ZimDownloadProgress = void Function(int receivedBytes, int totalBytes);

/// Servicio para consultar y descargar `.zim` en español directamente desde Kiwix.
class KiwixOpdsService {
  const KiwixOpdsService();

  static const String baseEntriesUrl =
      'https://library.kiwix.org/catalog/v2/entries';

  /// Construye la URL OPDS v2 filtrada en español.
  static Uri buildCatalogUri({
    String language = 'spa',
    String query = '',
    String category = '',
    int count = 40,
  }) {
    final params = <String, String>{
      'lang': language,
      'count': count.toString(),
    };
    if (query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    if (category.trim().isNotEmpty) {
      params['category'] = category.trim();
    }
    return Uri.parse(baseEntriesUrl).replace(queryParameters: params);
  }

  /// Términos excluidos del catálogo Kiwix (por nombre interno o título).
  static const List<String> excludedKeywords = <String>[
    'actor',
    'actores',
    'movies',
    'baloncesto',
    'basketball',
    'futbol',
    'fútbol',
    'football',
    'venezuela',
  ];

  /// Devuelve `true` si la entrada debe ocultarse del catálogo filtrado.
  static bool isExcludedEntry(KiwixCatalogEntry entry) {
    final haystack = '${entry.title} ${entry.name} ${entry.summary}'
        .toLowerCase();
    for (final keyword in excludedKeywords) {
      if (haystack.contains(keyword)) return true;
    }
    return false;
  }

  /// Descarga el feed XML oficial de Kiwix y devuelve las entradas filtradas.
  Future<List<KiwixCatalogEntry>> fetchSpanishEntries({
    String query = '',
    String category = '',
    int count = 40,
  }) async {
    final uri = buildCatalogUri(
      language: 'spa',
      query: query,
      category: category,
      count: count,
    );
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/atom+xml,application/xml');
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'Kiwix respondió con código HTTP ${response.statusCode}.',
          uri: uri,
        );
      }
      final xmlText = await response.transform(const Utf8Decoder()).join();
      return parseOpdsXml(xmlText)
          .where((entry) => !isExcludedEntry(entry))
          .toList();
    } finally {
      client.close(force: true);
    }
  }

  /// Parsea el XML Atom/OPDS v2 devuelto por `library.kiwix.org`.
  static List<KiwixCatalogEntry> parseOpdsXml(String xmlText) {
    final document = XmlDocument.parse(xmlText);
    final entries = <KiwixCatalogEntry>[];

    for (final node in document.findAllElements('entry')) {
      final links = node.findElements('link');
      XmlElement? zimLink;
      for (final link in links) {
        final rel = link.getAttribute('rel') ?? '';
        final type = link.getAttribute('type') ?? '';
        if (rel.contains('acquisition') && type == 'application/x-zim') {
          zimLink = link;
          break;
        }
      }
      if (zimLink == null) continue;

      final href = (zimLink.getAttribute('href') ?? '').trim();
      final uri = Uri.tryParse(href);
      if (uri == null || uri.scheme.toLowerCase() != 'https') continue;

      final length = int.tryParse(zimLink.getAttribute('length') ?? '') ?? 0;
      final id = _firstText(node, 'id');
      final title = _firstText(node, 'title');
      final updatedRaw = _firstText(node, 'updated');
      final updatedDate = updatedRaw.length >= 10
          ? updatedRaw.substring(0, 10)
          : updatedRaw;

      final authorEl = node.findElements('author').firstOrNull;
      final authorName =
          authorEl != null ? _firstText(authorEl, 'name') : '';

      entries.add(
        KiwixCatalogEntry(
          id: id.isNotEmpty ? id : href,
          title: title.isNotEmpty ? title : 'Archivo ZIM',
          summary: _firstText(node, 'summary'),
          language: _firstText(node, 'language'),
          name: _firstText(node, 'name'),
          flavour: _firstText(node, 'flavour'),
          category: _firstText(node, 'category'),
          articleCount: int.tryParse(_firstText(node, 'articleCount')) ?? 0,
          mediaCount: int.tryParse(_firstText(node, 'mediaCount')) ?? 0,
          updatedDate: updatedDate,
          author: authorName,
          downloadUrl: href,
          sizeBytes: length,
        ),
      );
    }

    return entries;
  }

  /// Descarga un `.zim` desde Kiwix con soporte de reanudación HTTP `Range`.
  Future<File> downloadZimEntry({
    required KiwixCatalogEntry entry,
    required StorageMetricsService storageMetrics,
    required bool Function() isCancelled,
    ZimDownloadProgress? onProgress,
  }) async {
    final uri = Uri.parse(entry.downloadUrl);
    if (uri.scheme.toLowerCase() != 'https') {
      throw const FormatException('Solo se permiten descargas HTTPS de Kiwix.');
    }

    await storageMetrics.ensureDirectories();
    final rawName = p.basename(uri.path);
    final safeBase = DocumentStorageService.sanitizeFilename(
      p.basenameWithoutExtension(rawName),
    );
    final finalFile = File(
      p.join(storageMetrics.encyclopediasDirectory.path, '$safeBase.zim'),
    );
    if (await finalFile.exists() &&
        entry.sizeBytes > 0 &&
        await finalFile.length() == entry.sizeBytes) {
      onProgress?.call(entry.sizeBytes, entry.sizeBytes);
      return finalFile;
    }

    final partFile = File(
      p.join(storageMetrics.tempDirectory.path, '$safeBase.zim.part'),
    );
    var existingBytes = await partFile.exists() ? await partFile.length() : 0;

    if (entry.sizeBytes > 0) {
      final remaining = (entry.sizeBytes - existingBytes).clamp(0, entry.sizeBytes);
      final enough = await storageMetrics.hasEnoughSpace(remaining + 10 * 1024 * 1024);
      if (!enough) {
        throw FileSystemException(
          'Espacio insuficiente para descargar ${DocumentStorageService.formatBytes(entry.sizeBytes)}.',
        );
      }
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25);
    IOSink? sink;
    try {
      final request = await client.getUrl(uri);
      if (existingBytes > 0) {
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=$existingBytes-');
      }
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok &&
          response.statusCode != HttpStatus.partialContent) {
        throw HttpException(
          'Error al descargar desde Kiwix (HTTP ${response.statusCode}).',
          uri: uri,
        );
      }

      final isResumed = response.statusCode == HttpStatus.partialContent;
      if (!isResumed) existingBytes = 0;

      final activeSink = partFile.openWrite(
        mode: isResumed ? FileMode.append : FileMode.write,
      );
      sink = activeSink;

      var received = existingBytes;
      final total = entry.sizeBytes > 0
          ? entry.sizeBytes
          : (response.contentLength > 0 ? response.contentLength + existingBytes : 0);
      var lastNotifyMs = 0;

      await for (final chunk in response) {
        if (isCancelled()) {
          await activeSink.flush();
          await activeSink.close();
          sink = null;
          throw const _CancelledDownloadException();
        }
        activeSink.add(chunk);
        received += chunk.length;
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        if (nowMs - lastNotifyMs >= 250) {
          lastNotifyMs = nowMs;
          onProgress?.call(received, total);
        }
      }

      await activeSink.flush();
      await activeSink.close();
      sink = null;

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await partFile.rename(finalFile.path);
      onProgress?.call(received, total > 0 ? total : received);
      return finalFile;
    } finally {
      await sink?.close();
      client.close(force: true);
    }
  }

  static String _firstText(XmlElement parent, String tagName) {
    return parent.findElements(tagName).firstOrNull?.innerText.trim() ?? '';
  }
}

class _CancelledDownloadException implements Exception {
  const _CancelledDownloadException();

  @override
  String toString() => 'Descarga cancelada.';
}
