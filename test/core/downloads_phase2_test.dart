import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:refugio_offline/core/database/app_database.dart';
import 'package:refugio_offline/core/downloads/download_manager.dart';
import 'package:refugio_offline/core/downloads/manifest_parser.dart';
import 'package:refugio_offline/core/models/package_item.dart';
import 'package:refugio_offline/core/storage/storage_metrics_service.dart';

void main() {
  group('ManifestParser', () {
    const validSha =
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';

    test('parsea un manifiesto HTTPS válido', () {
      final json = jsonEncode(<String, Object?>{
        'schema_version': 1,
        'name': 'Catálogo España',
        'updated_at': '2026-12-24',
        'packages': <Object?>[
          <String, Object?>{
            'id': 'mapa-navarra',
            'name': 'Mapa de Navarra',
            'description': 'Cartografía vectorial offline',
            'category': 'Mapas',
            'version': '2026.12',
            'download_size': 1024,
            'install_size': 1024,
            'source': 'OpenStreetMap',
            'license': 'ODbL',
            'updated_at': '2026-12-24',
            'sha256': validSha,
            'package_type': 'pmtiles',
            'url': 'https://ejemplo.org/navarra.pmtiles',
          },
        ],
      });

      final manifest = ManifestParser.parseJson(json, requireHttpsUrls: true);
      expect(manifest.catalogName, 'Catálogo España');
      expect(manifest.packages.length, 1);
      expect(manifest.packages.first.id, 'mapa-navarra');
      expect(manifest.packages.first.packageType, 'pmtiles');
    });

    test('rechaza URLs HTTP, hashes inválidos, IDs inseguros y duplicados', () {
      String makeJson(List<Map<String, Object?>> packages) =>
          jsonEncode(<String, Object?>{
            'name': 'Test',
            'packages': packages,
          });

      expect(
        () => ManifestParser.parseJson(
          makeJson(<Map<String, Object?>>[
            <String, Object?>{
              'id': 'pkg-http',
              'name': 'Inseguro',
              'version': '1.0',
              'download_size': 10,
              'sha256': validSha,
              'url': 'http://ejemplo.org/a.zip',
            },
          ]),
          requireHttpsUrls: true,
        ),
        throwsA(isA<ManifestValidationException>()),
      );

      expect(
        () => ManifestParser.parseJson(
          makeJson(<Map<String, Object?>>[
            <String, Object?>{
              'id': 'pkg-bad-sha',
              'name': 'Bad SHA',
              'version': '1.0',
              'download_size': 10,
              'sha256': '1234',
            },
          ]),
        ),
        throwsA(isA<ManifestValidationException>()),
      );

      expect(
        () => ManifestParser.parseJson(
          makeJson(<Map<String, Object?>>[
            <String, Object?>{
              'id': '../escape',
              'name': 'Malicioso',
              'version': '1.0',
              'download_size': 10,
              'sha256': validSha,
            },
          ]),
        ),
        throwsA(isA<ManifestValidationException>()),
      );

      expect(
        () => ManifestParser.parseJson(
          makeJson(<Map<String, Object?>>[
            <String, Object?>{
              'id': 'dup-pkg',
              'name': 'Uno',
              'version': '1.0',
              'download_size': 10,
              'sha256': validSha,
            },
            <String, Object?>{
              'id': 'dup-pkg',
              'name': 'Dos',
              'version': '1.0',
              'download_size': 10,
              'sha256': validSha,
            },
          ]),
        ),
        throwsA(isA<ManifestValidationException>()),
      );
    });
  });

  group('DownloadManager y StorageMetricsService', () {
    late Directory tempDir;
    late AppDatabase db;
    late StorageMetricsService metrics;
    late DownloadManager manager;
    late HttpServer server;
    late List<int> payload;
    late String payloadSha;
    late String? lastRangeHeader;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('refugio_phase2_');
      db = AppDatabase.openInMemory(seedEssentialGuides: false);
      metrics = StorageMetricsService(
        baseDirectoryPath: tempDir.path,
        diskSpaceOverride: () async => (
          totalBytes: 1024 * 1024 * 1024,
          availableBytes: 512 * 1024 * 1024,
        ),
      );
      await metrics.ensureDirectories();
      manager = DownloadManager(
        database: db,
        storageMetrics: metrics,
        requireHttps: false,
      );

      payload = utf8.encode(
        List<String>.filled(200, 'Datos de prueba PMTiles Navarra.').join('\n'),
      );
      payloadSha = sha256.convert(payload).toString();
      lastRangeHeader = null;

      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((HttpRequest req) async {
        lastRangeHeader = req.headers.value(HttpHeaders.rangeHeader);
        if (lastRangeHeader != null && lastRangeHeader!.startsWith('bytes=')) {
          final startStr =
              lastRangeHeader!.replaceFirst('bytes=', '').split('-').first;
          final start = int.tryParse(startStr) ?? 0;
          if (start >= 0 && start < payload.length) {
            req.response.statusCode = HttpStatus.partialContent;
            req.response.headers.set(
              HttpHeaders.contentRangeHeader,
              'bytes $start-${payload.length - 1}/${payload.length}',
            );
            req.response.add(payload.sublist(start));
            await req.response.close();
            return;
          }
        }
        req.response.statusCode = HttpStatus.ok;
        req.response.add(payload);
        await req.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
      db.close();
      await tempDir.delete(recursive: true);
    });

    test('descarga completa, verifica SHA-256, detecta actualización y desinstala',
        () async {
      final url = 'http://127.0.0.1:${server.port}/navarra.pmtiles';
      db.upsertPackagesFromManifest(<PackageItem>[
        PackageItem(
          id: 'mapa-navarra',
          name: 'Navarra',
          description: 'Mapa offline',
          category: PackageCategories.maps,
          version: '1.0',
          downloadSize: payload.length,
          installSize: payload.length,
          source: 'OSM',
          license: 'ODbL',
          updatedAt: '2026-12-24',
          sha256: payloadSha,
          downloadUrl: url,
          packageType: 'pmtiles',
        ),
      ]);

      final installed = await manager.startOrResumeDownload('mapa-navarra');
      expect(installed.status, PackageInstallStatus.installed);
      expect(installed.localPath, isNotNull);
      expect(await File(installed.localPath!).exists(), isTrue);
      expect(
        p.isWithin(metrics.mapsDirectory.path, installed.localPath!),
        isTrue,
      );

      // Actualización disponible cuando el manifiesto sube de versión.
      db.upsertPackagesFromManifest(<PackageItem>[
        installed.copyWith().letVersion('2.0'),
      ]);
      final updatedMeta = db.getPackageById('mapa-navarra')!;
      expect(updatedMeta.status, PackageInstallStatus.updateAvailable);

      // Desinstalar borra el archivo.
      await manager.uninstallPackage('mapa-navarra');
      expect(await File(installed.localPath!).exists(), isFalse);
      expect(
        db.getPackageById('mapa-navarra')!.status,
        PackageInstallStatus.available,
      );
    });

    test('reanuda descarga interrumpida usando cabecera HTTP Range', () async {
      final url = 'http://127.0.0.1:${server.port}/navarra.pmtiles';
      final pkg = PackageItem(
        id: 'mapa-resume',
        name: 'Navarra Resume',
        description: '',
        category: PackageCategories.maps,
        version: '1.0',
        downloadSize: payload.length,
        installSize: payload.length,
        source: 'OSM',
        license: 'ODbL',
        updatedAt: '2026-12-24',
        sha256: payloadSha,
        downloadUrl: url,
        packageType: 'pmtiles',
      );
      db.upsertPackagesFromManifest(<PackageItem>[pkg]);

      // Simula archivo .part a medias.
      const splitPoint = 512;
      final partFile = manager.partialFileFor(pkg);
      await partFile.writeAsBytes(payload.sublist(0, splitPoint));

      final finished = await manager.startOrResumeDownload(pkg.id);
      expect(lastRangeHeader, 'bytes=$splitPoint-');
      expect(finished.status, PackageInstallStatus.installed);
      expect(await File(finished.localPath!).length(), payload.length);
    });

    test('rechaza archivo corrupto cuando SHA-256 no coincide', () async {
      final url = 'http://127.0.0.1:${server.port}/corrupt.pmtiles';
      db.upsertPackagesFromManifest(<PackageItem>[
        PackageItem(
          id: 'pkg-corrupt',
          name: 'Corrupto',
          description: '',
          category: PackageCategories.maps,
          version: '1.0',
          downloadSize: payload.length,
          installSize: payload.length,
          source: 'Test',
          license: 'Test',
          updatedAt: '2026-12-24',
          sha256:
              '0000000000000000000000000000000000000000000000000000000000000000',
          downloadUrl: url,
          packageType: 'pmtiles',
        ),
      ]);

      await expectLater(
        manager.startOrResumeDownload('pkg-corrupt'),
        throwsA(isA<DownloadManagerException>()),
      );
      final after = db.getPackageById('pkg-corrupt')!;
      expect(after.status, PackageInstallStatus.error);
      expect(after.lastError, contains('SHA-256'));
      expect(await manager.partialFileFor(after).exists(), isFalse);
    });

    test('comprueba espacio disponible antes de descargar', () async {
      final tightMetrics = StorageMetricsService(
        baseDirectoryPath: tempDir.path,
        diskSpaceOverride: () async => (
          totalBytes: 100 * 1024 * 1024,
          availableBytes: 1024,
        ),
      );
      final tightManager = DownloadManager(
        database: db,
        storageMetrics: tightMetrics,
        requireHttps: false,
      );

      db.upsertPackagesFromManifest(<PackageItem>[
        PackageItem(
          id: 'pkg-big',
          name: 'Grande',
          description: '',
          category: PackageCategories.encyclopedia,
          version: '1.0',
          downloadSize: payload.length,
          installSize: payload.length,
          source: 'Kiwix',
          license: 'CC-BY-SA',
          updatedAt: '2026-12-24',
          sha256: payloadSha,
          downloadUrl: 'http://127.0.0.1:${server.port}/big.zim',
          packageType: 'zim',
        ),
      ]);

      await expectLater(
        tightManager.startOrResumeDownload('pkg-big'),
        throwsA(isA<DownloadManagerException>()),
      );
      expect(
        db.getPackageById('pkg-big')!.lastError,
        contains('Espacio insuficiente'),
      );
    });

    test('calcula desglose de almacenamiento y limpia temporales', () async {
      await File(p.join(metrics.mapsDirectory.path, 'a.pmtiles'))
          .writeAsBytes(List<int>.filled(100, 1));
      await File(p.join(metrics.tempDirectory.path, 'incomplete.part'))
          .writeAsBytes(List<int>.filled(250, 2));

      final before = await metrics.computeBreakdown();
      expect(before.mapsBytes, 100);
      expect(before.tempBytes, 250);
      expect(before.hasDeviceStats, isTrue);

      final freed = await metrics.clearTempFiles();
      expect(freed, 250);

      final after = await metrics.computeBreakdown();
      expect(after.tempBytes, 0);
      expect(after.mapsBytes, 100);
    });

    test('desinstalar un paquete no afecta a otro paquete instalado', () async {
      final url = 'http://127.0.0.1:${server.port}/navarra.pmtiles';
      db.upsertPackagesFromManifest(<PackageItem>[
        PackageItem(
          id: 'pkg-a',
          name: 'Paquete A',
          description: '',
          category: PackageCategories.maps,
          version: '1.0',
          downloadSize: payload.length,
          installSize: payload.length,
          source: 'OSM',
          license: 'ODbL',
          updatedAt: '2026-12-24',
          sha256: payloadSha,
          downloadUrl: url,
          packageType: 'pmtiles',
        ),
        PackageItem(
          id: 'pkg-b',
          name: 'Paquete B',
          description: '',
          category: PackageCategories.encyclopedia,
          version: '1.0',
          downloadSize: payload.length,
          installSize: payload.length,
          source: 'Kiwix',
          license: 'CC-BY-SA',
          updatedAt: '2026-12-24',
          sha256: payloadSha,
          downloadUrl: url,
          packageType: 'zim',
        ),
      ]);

      final instA = await manager.startOrResumeDownload('pkg-a');
      final instB = await manager.startOrResumeDownload('pkg-b');
      expect(await File(instA.localPath!).exists(), isTrue);
      expect(await File(instB.localPath!).exists(), isTrue);

      await manager.uninstallPackage('pkg-a');
      expect(await File(instA.localPath!).exists(), isFalse);
      expect(await File(instB.localPath!).exists(), isTrue);
      expect(
        db.getPackageById('pkg-b')!.status,
        PackageInstallStatus.installed,
      );
    });
  });
}

extension on PackageItem {
  PackageItem letVersion(String newVersion) {
    return PackageItem(
      id: id,
      name: name,
      description: description,
      category: category,
      version: newVersion,
      downloadSize: downloadSize,
      installSize: installSize,
      source: source,
      license: license,
      updatedAt: updatedAt,
      sha256: this.sha256,
      downloadUrl: downloadUrl,
      packageType: packageType,
    );
  }
}
