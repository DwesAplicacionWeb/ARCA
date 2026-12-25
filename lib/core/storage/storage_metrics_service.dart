import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Desglose real del almacenamiento ocupado por Refugio Offline.
class StorageBreakdown {
  const StorageBreakdown({
    required this.totalDeviceBytes,
    required this.availableDeviceBytes,
    required this.mapsBytes,
    required this.encyclopediasBytes,
    required this.documentsBytes,
    required this.packagesBytes,
    required this.indexBytes,
    required this.tempBytes,
  });

  final int totalDeviceBytes;
  final int availableDeviceBytes;
  final int mapsBytes;
  final int encyclopediasBytes;
  final int documentsBytes;
  final int packagesBytes;
  final int indexBytes;
  final int tempBytes;

  int get totalAppBytes =>
      mapsBytes +
      encyclopediasBytes +
      documentsBytes +
      packagesBytes +
      indexBytes +
      tempBytes;

  bool get hasDeviceStats => totalDeviceBytes > 0;
}

/// Consulta espacio real mediante `StatFs` en Android y calcula uso por carpeta.
class StorageMetricsService {
  StorageMetricsService({
    required this.baseDirectoryPath,
    this.diskSpaceOverride,
  });

  final String baseDirectoryPath;

  /// Inyección opcional para pruebas unitarias sin canal nativo Android.
  final Future<({int totalBytes, int availableBytes})> Function()?
      diskSpaceOverride;

  static const MethodChannel _channel =
      MethodChannel('com.refugiooffline.app/storage');

  Directory get mapsDirectory => Directory(p.join(baseDirectoryPath, 'maps'));
  Directory get encyclopediasDirectory =>
      Directory(p.join(baseDirectoryPath, 'encyclopedias'));
  Directory get documentsDirectory =>
      Directory(p.join(baseDirectoryPath, 'documents'));
  Directory get packagesDirectory =>
      Directory(p.join(baseDirectoryPath, 'packages'));
  Directory get tempDirectory => Directory(p.join(baseDirectoryPath, 'temp'));

  Future<void> ensureDirectories() async {
    for (final dir in <Directory>[
      mapsDirectory,
      encyclopediasDirectory,
      documentsDirectory,
      packagesDirectory,
      tempDirectory,
    ]) {
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
    }
  }

  /// Devuelve espacio total y disponible del volumen donde reside la app.
  Future<({int totalBytes, int availableBytes})> getDiskSpace() async {
    final override = diskSpaceOverride;
    if (override != null) {
      return override();
    }

    if (!Platform.isAndroid) {
      return (totalBytes: 0, availableBytes: 0);
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'getDiskSpace',
        <String, Object?>{'path': baseDirectoryPath},
      );
      final total = (result?['totalBytes'] as num?)?.toInt() ?? 0;
      final available = (result?['availableBytes'] as num?)?.toInt() ?? 0;
      return (totalBytes: total, availableBytes: available);
    } on PlatformException {
      return (totalBytes: 0, availableBytes: 0);
    } on MissingPluginException {
      return (totalBytes: 0, availableBytes: 0);
    }
  }

  /// Calcula el desglose completo de almacenamiento ocupado.
  Future<StorageBreakdown> computeBreakdown() async {
    await ensureDirectories();
    final disk = await getDiskSpace();
    final dbFileSize = await _sqliteFilesSize();

    return StorageBreakdown(
      totalDeviceBytes: disk.totalBytes,
      availableDeviceBytes: disk.availableBytes,
      mapsBytes: await _directorySize(mapsDirectory),
      encyclopediasBytes: await _directorySize(encyclopediasDirectory),
      documentsBytes: await _directorySize(documentsDirectory),
      packagesBytes: await _directorySize(packagesDirectory),
      indexBytes: dbFileSize,
      tempBytes: await _tempFilesSize(),
    );
  }

  /// Verifica si hay espacio libre suficiente antes de iniciar una descarga/instalación.
  Future<bool> hasEnoughSpace(int requiredBytes) async {
    final disk = await getDiskSpace();
    if (disk.totalBytes <= 0) {
      // Si el entorno no reporta StatFs (ej. escritorio), no bloquear.
      return true;
    }
    return disk.availableBytes >= requiredBytes;
  }

  /// Elimina archivos temporales e incompletos (`.part`).
  Future<int> clearTempFiles() async {
    var deletedBytes = 0;
    if (await tempDirectory.exists()) {
      await for (final entity in tempDirectory.list(recursive: true)) {
        if (entity is File) {
          deletedBytes += await entity.length();
          await entity.delete();
        }
      }
    }
    if (await documentsDirectory.exists()) {
      await for (final entity in documentsDirectory.list(recursive: true)) {
        if (entity is File && entity.path.endsWith('.part')) {
          deletedBytes += await entity.length();
          await entity.delete();
        }
      }
    }
    return deletedBytes;
  }

  Future<int> _directorySize(Directory dir) async {
    if (!await dir.exists()) return 0;
    var total = 0;
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File && !entity.path.endsWith('.part')) {
        total += await entity.length();
      }
    }
    return total;
  }

  Future<int> _tempFilesSize() async {
    var total = 0;
    if (await tempDirectory.exists()) {
      await for (final entity
          in tempDirectory.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
    }
    if (await documentsDirectory.exists()) {
      await for (final entity
          in documentsDirectory.list(recursive: true, followLinks: false)) {
        if (entity is File && entity.path.endsWith('.part')) {
          total += await entity.length();
        }
      }
    }
    return total;
  }

  Future<int> _sqliteFilesSize() async {
    var total = 0;
    for (final suffix in <String>['', '-wal', '-shm']) {
      final file = File(p.join(baseDirectoryPath, 'refugio_offline.db$suffix'));
      if (await file.exists()) {
        total += await file.length();
      }
    }
    return total;
  }
}
