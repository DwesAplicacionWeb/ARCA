import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:refugio_offline/core/updates/app_update_service.dart';

void main() {
  group('AppUpdateService (GitHub Releases)', () {
    test('valida nombres de repositorio usuario/repo', () {
      expect(AppUpdateService.isValidRepo('alvaro/arca'), isTrue);
      expect(AppUpdateService.isValidRepo('mi-org/ARCA_Android.app'), isTrue);
      expect(AppUpdateService.isValidRepo(''), isFalse);
      expect(AppUpdateService.isValidRepo('https://github.com/a/b'), isFalse);
      expect(AppUpdateService.isValidRepo('solo-nombre'), isFalse);
    });

    test('compara versiones semánticas correctamente', () {
      expect(AppUpdateService.isNewerVersion('v1.0.1', '1.0.0'), isTrue);
      expect(AppUpdateService.isNewerVersion('1.2.0', '1.1.9'), isTrue);
      expect(AppUpdateService.isNewerVersion('v2.0.0', '1.99.99'), isTrue);
      expect(AppUpdateService.isNewerVersion('1.0.0', '1.0.0'), isFalse);
      expect(AppUpdateService.isNewerVersion('v0.9.9', '1.0.0'), isFalse);
      expect(AppUpdateService.isNewerVersion('1.0.0+5', '1.0.0'), isFalse);
    });

    test('elige el APK correcto según ABI y extrae SHA-256 de las notas', () {
      const shaArm64 =
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      const shaV7a =
          'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

      final json = jsonEncode(<String, Object?>{
        'tag_name': 'v1.1.0',
        'body': 'Mejoras tácticas.\n'
            'app-arm64-v8a-release.apk $shaArm64\n'
            'app-armeabi-v7a-release.apk $shaV7a\n',
        'assets': <Object?>[
          <String, Object?>{
            'name': 'app-armeabi-v7a-release.apk',
            'size': 51000000,
            'browser_download_url':
                'https://github.com/alvaro/arca/releases/download/v1.1.0/app-armeabi-v7a-release.apk',
          },
          <String, Object?>{
            'name': 'app-arm64-v8a-release.apk',
            'size': 61000000,
            'browser_download_url':
                'https://github.com/alvaro/arca/releases/download/v1.1.0/app-arm64-v8a-release.apk',
          },
        ],
      });

      final arm64 = AppUpdateService.parseReleaseJson(
        rawJson: json,
        currentVersion: '1.0.0',
        primaryAbi: 'arm64-v8a',
      );
      expect(arm64, isNotNull);
      expect(arm64!.apkName, 'app-arm64-v8a-release.apk');
      expect(arm64.sha256Hex, shaArm64);

      final v7a = AppUpdateService.parseReleaseJson(
        rawJson: json,
        currentVersion: '1.0.0',
        primaryAbi: 'armeabi-v7a',
      );
      expect(v7a, isNotNull);
      expect(v7a!.apkName, 'app-armeabi-v7a-release.apk');
      expect(v7a.sha256Hex, shaV7a);

      // Si ya está en la misma versión, devuelve null.
      final same = AppUpdateService.parseReleaseJson(
        rawJson: json,
        currentVersion: '1.1.0',
        primaryAbi: 'arm64-v8a',
      );
      expect(same, isNull);
    });
  });
}
