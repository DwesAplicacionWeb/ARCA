import 'dart:io';

import 'package:flutter/services.dart';

import '../models/zim_models.dart';

/// Excepción controlada para errores del puente nativo ZIM (`libkiwix`).
class ZimException implements Exception {
  const ZimException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Servicio Dart sobre el canal nativo Android `com.refugiooffline.app/zim`.
class ZimService {
  const ZimService();

  static const MethodChannel _channel =
      MethodChannel('com.refugiooffline.app/zim');

  bool get isSupportedPlatform => Platform.isAndroid;

  /// Abre un `.zim` mediante `org.kiwix:libkiwix` y devuelve sus metadatos.
  Future<ZimArchiveItem> openArchive(String filePath) async {
    if (!isSupportedPlatform) {
      throw const ZimException(
        'La lectura nativa de archivos ZIM solo está disponible en Android.',
      );
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'openArchive',
        <String, Object?>{'filePath': filePath},
      );
      if (result == null) {
        throw const ZimException('No se obtuvieron metadatos del archivo ZIM.');
      }

      return ZimArchiveItem(
        id: (result['archiveId'] as String?) ?? filePath.hashCode.toString(),
        title: (result['title'] as String?) ?? 'Enciclopedia ZIM',
        description: (result['description'] as String?) ?? '',
        language: (result['language'] as String?) ?? '',
        date: (result['date'] as String?) ?? '',
        creator: (result['creator'] as String?) ?? '',
        filePath: (result['filePath'] as String?) ?? filePath,
        fileSize: (result['fileSize'] as num?)?.toInt() ?? 0,
        articleCount: (result['articleCount'] as num?)?.toInt() ?? 0,
        mediaCount: (result['mediaCount'] as num?)?.toInt() ?? 0,
        mainPath: (result['mainPath'] as String?) ?? '',
        hasFulltextIndex: (result['hasFulltextIndex'] as bool?) ?? false,
        addedAt: DateTime.now(),
      );
    } on PlatformException catch (e) {
      throw ZimException(e.message ?? 'No se pudo abrir el archivo ZIM.');
    }
  }

  /// Libera la instancia nativa de un archivo `.zim` abierto.
  Future<void> closeArchive(String archiveId) async {
    if (!isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<void>(
        'closeArchive',
        <String, Object?>{'archiveId': archiveId},
      );
    } on PlatformException {
      // Silencioso al cerrar.
    }
  }

  /// Busca dentro de un archivo `.zim` sin duplicar sus artículos en SQLite.
  Future<List<ZimSearchHit>> searchInArchive({
    required ZimArchiveItem archive,
    required String query,
    int limit = 20,
  }) async {
    if (!isSupportedPlatform) return const <ZimSearchHit>[];
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <ZimSearchHit>[];

    try {
      final raw = await _channel.invokeListMethod<dynamic>(
        'search',
        <String, Object?>{
          'filePath': archive.filePath,
          'archiveTitle': archive.title,
          'query': trimmed,
          'limit': limit,
        },
      );
      if (raw == null) return const <ZimSearchHit>[];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(ZimSearchHit.fromChannelMap)
          .toList();
    } on PlatformException {
      return const <ZimSearchHit>[];
    }
  }

  /// Abre un artículo en el visor nativo Android `ZimArticleActivity`.
  Future<void> openArticle({
    required String filePath,
    required String entryPath,
    required String title,
    int textZoom = 100,
  }) async {
    if (!isSupportedPlatform) {
      throw const ZimException(
        'El visor nativo de artículos ZIM solo está disponible en Android.',
      );
    }
    try {
      await _channel.invokeMethod<void>(
        'openArticle',
        <String, Object?>{
          'filePath': filePath,
          'entryPath': entryPath,
          'title': title,
          'textZoom': textZoom.clamp(70, 200),
        },
      );
    } on PlatformException catch (e) {
      throw ZimException(e.message ?? 'No se pudo abrir el artículo ZIM.');
    }
  }
}
