import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../models/document_item.dart';

/// Excepción controlada para errores de validación o almacenamiento local.
class StorageValidationException implements Exception {
  const StorageValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Resultado de copiar un documento al almacenamiento privado de la app.
class StoredDocumentFile {
  const StoredDocumentFile({
    required this.storedPath,
    required this.fileSize,
    required this.sha256Hex,
    required this.format,
    required this.originalFilename,
  });

  final String storedPath;
  final int fileSize;
  final String sha256Hex;
  final DocumentFormat format;
  final String originalFilename;
}

/// Gestiona validación, hash SHA-256 en streaming y copia segura de archivos.
class DocumentStorageService {
  DocumentStorageService({required this.baseDirectoryPath});

  final String baseDirectoryPath;

  static const Set<String> allowedExtensions = <String>{
    '.pdf',
    '.epub',
    '.txt',
  };

  Directory get documentsDirectory =>
      Directory(p.join(baseDirectoryPath, 'documents'));

  Future<Directory> ensureDocumentsDirectory() async {
    final dir = documentsDirectory;
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Valida el formato soportado por extensión.
  DocumentFormat validateAndParseFormat(String filename) {
    final ext = p.extension(filename).toLowerCase();
    if (!allowedExtensions.contains(ext)) {
      throw StorageValidationException(
        'Formato no soportado ($ext). Solo se admiten PDF, EPUB y TXT.',
      );
    }
    return switch (ext) {
      '.pdf' => DocumentFormat.pdf,
      '.epub' => DocumentFormat.epub,
      '.txt' => DocumentFormat.txt,
      _ => throw const StorageValidationException('Formato no soportado.'),
    };
  }

  /// Calcula SHA-256 en streaming sin cargar el archivo completo en RAM.
  Future<String> computeSha256(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw const StorageValidationException(
        'No se encontró el archivo seleccionado.',
      );
    }
    late Digest digest;
    final sink = ChunkedConversionSink<Digest>.withCallback(
      (chunks) {
        digest = chunks.first;
      },
    );
    final inputSink = sha256.startChunkedConversion(sink);
    await for (final chunk in file.openRead()) {
      inputSink.add(chunk);
    }
    inputSink.close();
    return digest.toString();
  }

  /// Valida el archivo origen y devuelve su tamaño y SHA-256 sin copiarlo aún.
  Future<({DocumentFormat format, int fileSize, String sha256Hex})>
      inspectSourceFile(String sourcePath, String originalFilename) async {
    final format = validateAndParseFormat(originalFilename);
    final file = File(sourcePath);
    if (!await file.exists()) {
      throw const StorageValidationException(
        'No se pudo acceder al archivo seleccionado.',
      );
    }
    final size = await file.length();
    if (size <= 0) {
      throw const StorageValidationException(
        'El archivo está vacío o dañado.',
      );
    }
    final hash = await computeSha256(sourcePath);
    return (format: format, fileSize: size, sha256Hex: hash);
  }

  /// Copia un archivo en streaming al almacenamiento privado usando su hash como nombre seguro.
  Future<StoredDocumentFile> copyIntoManagedStorage({
    required String sourcePath,
    required String originalFilename,
    required DocumentFormat format,
    required int fileSize,
    required String sha256Hex,
  }) async {
    final dir = await ensureDocumentsDirectory();
    final safeBase = sanitizeFilename(p.basenameWithoutExtension(originalFilename));
    final shortHash = sha256Hex.substring(0, 12);
    final targetName = '${shortHash}_$safeBase.${format.value}';
    final targetPath = p.join(dir.path, targetName);
    final tempPath = '$targetPath.part';

    final sourceFile = File(sourcePath);
    final tempFile = File(tempPath);
    IOSink? out;
    try {
      out = tempFile.openWrite();
      await out.addStream(sourceFile.openRead());
      await out.flush();
      await out.close();
      out = null;

      final targetFile = File(targetPath);
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await tempFile.rename(targetPath);

      return StoredDocumentFile(
        storedPath: targetPath,
        fileSize: fileSize,
        sha256Hex: sha256Hex,
        format: format,
        originalFilename: originalFilename,
      );
    } catch (_) {
      await out?.close();
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
      rethrow;
    }
  }

  /// Elimina un archivo gestionado de forma segura si existe.
  Future<void> deleteManagedFile(String filePath) async {
    if (filePath.startsWith('essential://')) return;
    final dir = documentsDirectory.path;
    final normalizedTarget = p.normalize(filePath);
    final normalizedDir = p.normalize(dir);
    if (!p.isWithin(normalizedDir, normalizedTarget)) return;

    final file = File(normalizedTarget);
    if (await file.exists()) {
      await file.delete();
    }
  }

  /// Sanea un nombre de archivo para evitar rutas relativas o caracteres conflictivos.
  static String sanitizeFilename(String input) {
    final cleaned = input
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\-\.]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (cleaned.isEmpty) return 'documento';
    return cleaned.length > 48 ? cleaned.substring(0, 48) : cleaned;
  }

  /// Formatea bytes a texto legible en español (B, KB, MB, GB).
  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}
