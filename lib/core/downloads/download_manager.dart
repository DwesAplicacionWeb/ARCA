import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../database/app_database.dart';
import '../models/package_item.dart';
import '../storage/document_storage_service.dart';
import '../storage/storage_metrics_service.dart';
import 'manifest_parser.dart';

/// Excepción controlada para errores de descarga o integridad de paquetes.
class DownloadManagerException implements Exception {
  const DownloadManagerException(this.message);

  final String message;

  @override
  String toString() => message;
}

class _DownloadControl {
  bool pauseRequested = false;
  bool cancelRequested = false;
}

/// Callback para notificar cambios de estado o progreso a la UI.
typedef PackageProgressCallback = void Function(PackageItem package);

/// Gestor de descargas HTTPS reanudables, verificación SHA-256 e importación local.
class DownloadManager {
  DownloadManager({
    required this.database,
    required this.storageMetrics,
    this.requireHttps = true,
  });

  final AppDatabase database;
  final StorageMetricsService storageMetrics;
  final bool requireHttps;

  final Map<String, _DownloadControl> _activeControls =
      <String, _DownloadControl>{};

  bool isPackageActive(String packageId) => _activeControls.containsKey(packageId);

  /// Descarga y valida un manifiesto `catalog.json` remoto mediante HTTPS.
  Future<PackageManifest> fetchRemoteManifest(String manifestUrl) async {
    final trimmed = manifestUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasAuthority) {
      throw const DownloadManagerException(
        'La URL del manifiesto no es válida.',
      );
    }
    if (requireHttps && uri.scheme.toLowerCase() != 'https') {
      throw const DownloadManagerException(
        'El manifiesto remoto debe descargarse mediante HTTPS.',
      );
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw DownloadManagerException(
          'El servidor respondió con código ${response.statusCode}.',
        );
      }
      final body = await response.transform(const Utf8Decoder()).join();
      final manifest = ManifestParser.parseJson(
        body,
        requireHttpsUrls: requireHttps,
      );
      database.upsertPackagesFromManifest(manifest.packages);
      return manifest;
    } on DownloadManagerException {
      rethrow;
    } on ManifestValidationException catch (e) {
      throw DownloadManagerException(e.message);
    } catch (e) {
      throw DownloadManagerException(
        'No se pudo descargar el catálogo: $e',
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Importa un `catalog.json` local desde almacenamiento externo o USB.
  Future<PackageManifest> importLocalManifest(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw const DownloadManagerException(
        'No se encontró el archivo de manifiesto seleccionado.',
      );
    }
    final raw = await file.readAsString(encoding: utf8);
    try {
      final manifest = ManifestParser.parseJson(
        raw,
        requireHttpsUrls: requireHttps,
      );
      database.upsertPackagesFromManifest(manifest.packages);
      return manifest;
    } on ManifestValidationException catch (e) {
      throw DownloadManagerException(e.message);
    }
  }

  /// Devuelve el archivo temporal `.part` asociado a un paquete.
  File partialFileFor(PackageItem pkg) {
    final safeId = DocumentStorageService.sanitizeFilename(pkg.id);
    return File(p.join(storageMetrics.tempDirectory.path, '$safeId.part'));
  }

  /// Determina el directorio destino según el tipo de paquete.
  Directory targetDirectoryFor(PackageItem pkg) {
    return switch (pkg.packageType.toLowerCase()) {
      'pmtiles' => storageMetrics.mapsDirectory,
      'zim' => storageMetrics.encyclopediasDirectory,
      'pdf' || 'epub' || 'txt' => storageMetrics.documentsDirectory,
      _ => storageMetrics.packagesDirectory,
    };
  }

  /// Descarga (o reanuda) un paquete verificando espacio libre e integridad SHA-256.
  Future<PackageItem> startOrResumeDownload(
    String packageId, {
    PackageProgressCallback? onProgress,
  }) async {
    final pkg = database.getPackageById(packageId);
    if (pkg == null) {
      throw const DownloadManagerException('Paquete no encontrado.');
    }
    if (_activeControls.containsKey(packageId)) {
      return pkg;
    }

    final url = pkg.downloadUrl?.trim();
    if (url == null || url.isEmpty) {
      throw const DownloadManagerException(
        'Este paquete no tiene URL de descarga configurada.',
      );
    }
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasAuthority) {
      throw const DownloadManagerException('URL de descarga inválida.');
    }
    if (requireHttps && uri.scheme.toLowerCase() != 'https') {
      throw const DownloadManagerException(
        'Solo se permiten descargas mediante conexiones HTTPS.',
      );
    }

    await storageMetrics.ensureDirectories();
    final partFile = partialFileFor(pkg);
    var existingBytes = await partFile.exists() ? await partFile.length() : 0;

    // Verificar espacio libre antes de iniciar o reanudar la descarga.
    final neededBytes = pkg.requiredSpaceBytes;
    final hasSpace = await storageMetrics.hasEnoughSpace(neededBytes);
    if (!hasSpace) {
      final msg =
          'Espacio insuficiente. Se necesitan al menos ${DocumentStorageService.formatBytes(neededBytes)}.';
      database.updatePackageProgress(
        packageId: packageId,
        status: PackageInstallStatus.error,
        downloadedBytes: existingBytes,
        lastError: msg,
      );
      throw DownloadManagerException(msg);
    }

    final control = _DownloadControl();
    _activeControls[packageId] = control;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    IOSink? sink;

    try {
      database.updatePackageProgress(
        packageId: packageId,
        status: PackageInstallStatus.downloading,
        downloadedBytes: existingBytes,
        clearError: true,
      );
      _emitProgress(packageId, onProgress);

      final request = await client.getUrl(uri);
      if (existingBytes > 0) {
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=$existingBytes-');
      }
      final response = await request.close();

      if (response.statusCode == HttpStatus.requestedRangeNotSatisfiable) {
        // El archivo .part ya puede estar completo o desfasado; comprobar SHA-256.
        if (existingBytes == pkg.downloadSize && pkg.downloadSize > 0) {
          return await _verifyAndFinalize(pkg, partFile, onProgress);
        }
        if (await partFile.exists()) {
          await partFile.delete();
        }
        existingBytes = 0;
        throw const DownloadManagerException(
          'La descarga parcial no coincide con el servidor. Se reiniciará al reintentar.',
        );
      }

      if (response.statusCode != HttpStatus.ok &&
          response.statusCode != HttpStatus.partialContent) {
        throw DownloadManagerException(
          'Error de descarga (HTTP ${response.statusCode}).',
        );
      }

      final isResumed = response.statusCode == HttpStatus.partialContent;
      if (!isResumed && existingBytes > 0) {
        // El servidor no soporta Range: reiniciar archivo parcial limpiamente.
        existingBytes = 0;
      }

      final activeSink = partFile.openWrite(
        mode: isResumed ? FileMode.append : FileMode.write,
      );
      sink = activeSink;

      var downloaded = existingBytes;
      var lastNotifyMs = 0;

      await for (final chunk in response) {
        if (control.cancelRequested) {
          await activeSink.flush();
          await activeSink.close();
          sink = null;
          if (await partFile.exists()) {
            await partFile.delete();
          }
          database.resetPackageToAvailable(packageId);
          _emitProgress(packageId, onProgress);
          return database.getPackageById(packageId)!;
        }
        if (control.pauseRequested) {
          await activeSink.flush();
          await activeSink.close();
          sink = null;
          database.updatePackageProgress(
            packageId: packageId,
            status: PackageInstallStatus.paused,
            downloadedBytes: downloaded,
            clearError: true,
          );
          _emitProgress(packageId, onProgress);
          return database.getPackageById(packageId)!;
        }

        activeSink.add(chunk);
        downloaded += chunk.length;

        final nowMs = DateTime.now().millisecondsSinceEpoch;
        if (nowMs - lastNotifyMs >= 250) {
          lastNotifyMs = nowMs;
          database.updatePackageProgress(
            packageId: packageId,
            status: PackageInstallStatus.downloading,
            downloadedBytes: downloaded,
          );
          _emitProgress(packageId, onProgress);
        }
      }

      await activeSink.flush();
      await activeSink.close();
      sink = null;

      database.updatePackageProgress(
        packageId: packageId,
        status: PackageInstallStatus.verifying,
        downloadedBytes: downloaded,
      );
      _emitProgress(packageId, onProgress);

      return await _verifyAndFinalize(pkg, partFile, onProgress);
    } on DownloadManagerException catch (e) {
      await sink?.close();
      database.updatePackageProgress(
        packageId: packageId,
        status: PackageInstallStatus.error,
        lastError: e.message,
      );
      _emitProgress(packageId, onProgress);
      rethrow;
    } catch (e) {
      await sink?.close();
      final msg = 'Descarga interrumpida: $e';
      database.updatePackageProgress(
        packageId: packageId,
        status: PackageInstallStatus.paused,
        lastError: msg,
      );
      _emitProgress(packageId, onProgress);
      throw DownloadManagerException(msg);
    } finally {
      _activeControls.remove(packageId);
      client.close(force: true);
    }
  }

  /// Solicita pausar una descarga activa conservando el `.part`.
  void pauseDownload(String packageId) {
    final control = _activeControls[packageId];
    if (control != null) {
      control.pauseRequested = true;
    }
  }

  /// Cancela una descarga activa o elimina un archivo `.part` incompleto.
  Future<void> cancelAndDeleteIncomplete(String packageId) async {
    final control = _activeControls[packageId];
    if (control != null) {
      control.cancelRequested = true;
      return;
    }
    final pkg = database.getPackageById(packageId);
    if (pkg == null) return;
    final partFile = partialFileFor(pkg);
    if (await partFile.exists()) {
      await partFile.delete();
    }
    database.resetPackageToAvailable(packageId);
  }

  /// Elimina un paquete instalado sin afectar a otros paquetes.
  Future<void> uninstallPackage(String packageId) async {
    final pkg = database.getPackageById(packageId);
    if (pkg == null) return;

    final localPath = pkg.localPath;
    if (localPath != null && localPath.isNotEmpty) {
      final normalizedBase = p.normalize(storageMetrics.baseDirectoryPath);
      final normalizedTarget = p.normalize(localPath);
      if (p.isWithin(normalizedBase, normalizedTarget)) {
        final file = File(normalizedTarget);
        if (await file.exists()) {
          await file.delete();
        }
      }
    }

    final partFile = partialFileFor(pkg);
    if (await partFile.exists()) {
      await partFile.delete();
    }

    database.resetPackageToAvailable(packageId);
  }

  /// Importa un archivo externo como paquete local (sin ejecutar código).
  Future<PackageItem> importExternalPackageFile({
    required String sourcePath,
    required String originalFilename,
    required String category,
    String license = 'Proporcionado por el usuario',
  }) async {
    await storageMetrics.ensureDirectories();
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw const DownloadManagerException(
        'No se pudo acceder al archivo seleccionado.',
      );
    }

    final size = await sourceFile.length();
    if (size <= 0) {
      throw const DownloadManagerException('El archivo está vacío.');
    }

    final hasSpace = await storageMetrics.hasEnoughSpace(size + 5 * 1024 * 1024);
    if (!hasSpace) {
      throw const DownloadManagerException(
        'No hay espacio suficiente para importar este paquete.',
      );
    }

    final hash = await computeFileSha256(sourcePath);
    final ext = p.extension(originalFilename).toLowerCase();
    final packageType = switch (ext) {
      '.zim' => 'zim',
      '.pmtiles' => 'pmtiles',
      '.pdf' => 'pdf',
      '.epub' => 'epub',
      '.txt' => 'txt',
      '.zip' => 'zip',
      _ => 'file',
    };

    final id = 'local_${hash.substring(0, 16)}';
    final existing = database.getPackageById(id);
    if (existing != null && existing.isInstalled) {
      throw DownloadManagerException(
        'Este paquete ya está instalado: "${existing.name}".',
      );
    }

    final safeName = DocumentStorageService.sanitizeFilename(
      p.basenameWithoutExtension(originalFilename),
    );
    final targetDir = switch (packageType) {
      'pmtiles' => storageMetrics.mapsDirectory,
      'zim' => storageMetrics.encyclopediasDirectory,
      'pdf' || 'epub' || 'txt' => storageMetrics.documentsDirectory,
      _ => storageMetrics.packagesDirectory,
    };
    final targetPath = p.join(targetDir.path, '${hash.substring(0, 12)}_$safeName$ext');
    final tempPath = '$targetPath.part';

    final tempFile = File(tempPath);
    IOSink? out;
    try {
      out = tempFile.openWrite();
      await out.addStream(sourceFile.openRead());
      await out.flush();
      await out.close();
      out = null;
      await tempFile.rename(targetPath);
    } catch (_) {
      await out?.close();
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
      rethrow;
    }

    final item = PackageItem(
      id: id,
      name: p.basenameWithoutExtension(originalFilename),
      description: 'Paquete importado localmente desde almacenamiento externo.',
      category: category,
      version: 'local',
      downloadSize: size,
      installSize: size,
      source: 'Importación local',
      license: license,
      updatedAt: DateTime.now().toIso8601String().split('T').first,
      sha256: hash,
      packageType: packageType,
      localPath: targetPath,
      installedVersion: 'local',
      status: PackageInstallStatus.installed,
      downloadedBytes: size,
    );

    database.upsertPackageDirect(item);
    return item;
  }

  /// Calcula SHA-256 en streaming de cualquier archivo grande sin cargarlo en RAM.
  static Future<String> computeFileSha256(String filePath) async {
    final file = File(filePath);
    late Digest digest;
    final sink = ChunkedConversionSink<Digest>.withCallback(
      (chunks) => digest = chunks.first,
    );
    final inputSink = sha256.startChunkedConversion(sink);
    await for (final chunk in file.openRead()) {
      inputSink.add(chunk);
    }
    inputSink.close();
    return digest.toString().toLowerCase();
  }

  Future<PackageItem> _verifyAndFinalize(
    PackageItem pkg,
    File partFile,
    PackageProgressCallback? onProgress,
  ) async {
    final actualHash = await computeFileSha256(partFile.path);
    if (actualHash != pkg.sha256.toLowerCase()) {
      await partFile.delete();
      const msg =
          'Verificación SHA-256 fallida: el archivo descargado está corrupto o no coincide con el manifiesto.';
      database.updatePackageProgress(
        packageId: pkg.id,
        status: PackageInstallStatus.error,
        downloadedBytes: 0,
        lastError: msg,
      );
      _emitProgress(pkg.id, onProgress);
      throw const DownloadManagerException(msg);
    }

    database.updatePackageProgress(
      packageId: pkg.id,
      status: PackageInstallStatus.installing,
    );
    _emitProgress(pkg.id, onProgress);

    final targetDir = targetDirectoryFor(pkg);
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final ext = pkg.packageType == 'file' ? '.pkg' : '.${pkg.packageType}';
    final safeId = DocumentStorageService.sanitizeFilename(pkg.id);
    final finalPath = p.join(targetDir.path, '${safeId}_${pkg.sha256.substring(0, 8)}$ext');
    final finalFile = File(finalPath);
    if (await finalFile.exists()) {
      await finalFile.delete();
    }
    await partFile.rename(finalPath);

    final finalSize = await File(finalPath).length();
    database.updatePackageProgress(
      packageId: pkg.id,
      status: PackageInstallStatus.installed,
      downloadedBytes: finalSize,
      localPath: finalPath,
      installedVersion: pkg.version,
      clearError: true,
    );
    _emitProgress(pkg.id, onProgress);
    return database.getPackageById(pkg.id)!;
  }

  void _emitProgress(String packageId, PackageProgressCallback? onProgress) {
    if (onProgress == null) return;
    final current = database.getPackageById(packageId);
    if (current != null) {
      onProgress(current);
    }
  }
}
