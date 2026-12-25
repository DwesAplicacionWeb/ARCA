import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../storage/storage_metrics_service.dart';

/// Información de una nueva versión encontrada en GitHub Releases.
class AppUpdateInfo {
  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestTag,
    required this.latestVersion,
    required this.releaseNotes,
    required this.apkDownloadUrl,
    required this.apkName,
    required this.apkSizeBytes,
    this.sha256Hex,
  });

  final String currentVersion;
  final String latestTag;
  final String latestVersion;
  final String releaseNotes;
  final String apkDownloadUrl;
  final String apkName;
  final int apkSizeBytes;
  final String? sha256Hex;
}

/// Callback de progreso al descargar una actualización desde GitHub Releases.
typedef UpdateDownloadProgress = void Function(int received, int total);

/// Servicio ligero de autoactualización desde GitHub Releases.
///
/// Funciona 100 % en silencio si no hay red, si está desactivado o si no hay
/// repositorio configurado. Nunca bloquea el uso offline.
class AppUpdateService {
  const AppUpdateService();

  static const MethodChannel _channel =
      MethodChannel('com.refugiooffline.app/storage');

  static final RegExp _repoPattern =
      RegExp(r'^[a-zA-Z0-9_.\-]{1,100}/[a-zA-Z0-9_.\-]{1,100}$');
  static final RegExp _shaPattern = RegExp(r'\b([a-fA-F0-9]{64})\b');

  /// Valida formato `usuario/repositorio`.
  static bool isValidRepo(String repo) => _repoPattern.hasMatch(repo.trim());

  /// Compara versiones semánticas (`v1.2.3` vs `1.0.0`).
  /// Devuelve `true` si [candidate] es estrictamente más reciente que [current].
  static bool isNewerVersion(String candidate, String current) {
    final cParts = _parseVersionParts(candidate);
    final aParts = _parseVersionParts(current);
    final maxLen = cParts.length > aParts.length ? cParts.length : aParts.length;
    for (var i = 0; i < maxLen; i++) {
      final cv = i < cParts.length ? cParts[i] : 0;
      final av = i < aParts.length ? aParts[i] : 0;
      if (cv > av) return true;
      if (cv < av) return false;
    }
    return false;
  }

  static List<int> _parseVersionParts(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first.split('-').first;
    if (cleaned.isEmpty) return const <int>[0];
    return cleaned
        .split('.')
        .map((part) => int.tryParse(part.trim()) ?? 0)
        .toList();
  }

  /// Obtiene la versión y ABI principal desde Android (`MainActivity.kt`).
  Future<({String versionName, String primaryAbi})> getInstalledAppInfo() async {
    if (!Platform.isAndroid) {
      return (versionName: '1.0.0', primaryAbi: 'arm64-v8a');
    }
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>('getAppInfo');
      return (
        versionName: (map?['versionName'] as String?) ?? '1.0.0',
        primaryAbi: (map?['primaryAbi'] as String?) ?? 'arm64-v8a',
      );
    } catch (_) {
      return (versionName: '1.0.0', primaryAbi: 'arm64-v8a');
    }
  }

  /// Analiza el JSON de `GET /repos/{owner}/{repo}/releases/latest`.
  static AppUpdateInfo? parseReleaseJson({
    required String rawJson,
    required String currentVersion,
    required String primaryAbi,
  }) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, Object?>) return null;

    final tag = (decoded['tag_name'] as String?)?.trim() ?? '';
    if (tag.isEmpty) return null;
    if (!isNewerVersion(tag, currentVersion)) return null;

    final assets = decoded['assets'];
    if (assets is! List<Object?> || assets.isEmpty) return null;

    final apkAssets = <Map<String, Object?>>[];
    for (final a in assets) {
      if (a is Map<String, Object?>) {
        final name = ((a['name'] as String?) ?? '').toLowerCase();
        final url = ((a['browser_download_url'] as String?) ?? '').trim();
        if (name.endsWith('.apk') && url.startsWith('https://')) {
          apkAssets.add(a);
        }
      }
    }
    if (apkAssets.isEmpty) return null;

    final chosen = _pickBestApk(apkAssets, primaryAbi);
    final url = (chosen['browser_download_url']! as String).trim();
    final name = (chosen['name']! as String).trim();
    final size = (chosen['size'] as num?)?.toInt() ?? 0;
    final body = (decoded['body'] as String?)?.trim() ?? '';
    final shaMatch = _extractShaForAsset(body, name);

    return AppUpdateInfo(
      currentVersion: currentVersion,
      latestTag: tag,
      latestVersion: tag.replaceFirst(RegExp(r'^[vV]'), ''),
      releaseNotes: body,
      apkDownloadUrl: url,
      apkName: name,
      apkSizeBytes: size,
      sha256Hex: shaMatch,
    );
  }

  static Map<String, Object?> _pickBestApk(
    List<Map<String, Object?>> apks,
    String primaryAbi,
  ) {
    final abiLower = primaryAbi.toLowerCase();
    for (final a in apks) {
      final name = ((a['name'] as String?) ?? '').toLowerCase();
      if (name.contains(abiLower)) return a;
    }
    for (final a in apks) {
      final name = ((a['name'] as String?) ?? '').toLowerCase();
      if (name.contains('universal') ||
          (!name.contains('arm64') &&
              !name.contains('armeabi') &&
              !name.contains('x86'))) {
        return a;
      }
    }
    return apks.first;
  }

  static String? _extractShaForAsset(String notes, String apkName) {
    for (final line in notes.split('\n')) {
      if (line.toLowerCase().contains(apkName.toLowerCase())) {
        final match = _shaPattern.firstMatch(line);
        if (match != null) return match.group(1)!.toLowerCase();
      }
    }
    final fallback = _shaPattern.firstMatch(notes);
    return fallback?.group(1)?.toLowerCase();
  }

  /// Comprueba si existe un release más reciente en GitHub (timeout corto).
  Future<AppUpdateInfo?> checkLatestRelease(
    String githubRepo, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final repo = githubRepo.trim();
    if (!isValidRepo(repo)) return null;

    final info = await getInstalledAppInfo();
    final uri = Uri.https('api.github.com', '/repos/$repo/releases/latest');
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final req = await client.getUrl(uri).timeout(timeout);
      req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      req.headers.set(HttpHeaders.userAgentHeader, 'ARCA-Android-App');
      final res = await req.close().timeout(timeout);
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final body = await res.transform(const Utf8Decoder()).join().timeout(timeout);
      return parseReleaseJson(
        rawJson: body,
        currentVersion: info.versionName,
        primaryAbi: info.primaryAbi,
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Descarga el APK por HTTPS en `temp/`, verifica SHA-256 si existe y lanza el instalador.
  Future<File> downloadAndInstallApk({
    required AppUpdateInfo update,
    required StorageMetricsService storageMetrics,
    UpdateDownloadProgress? onProgress,
  }) async {
    final uri = Uri.parse(update.apkDownloadUrl);
    if (uri.scheme.toLowerCase() != 'https') {
      throw const FormatException('Solo se permiten descargas HTTPS.');
    }
    await storageMetrics.ensureDirectories();
    final targetFile = File(
      p.join(storageMetrics.tempDirectory.path, 'arca_update.apk'),
    );

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    IOSink? sink;
    try {
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.userAgentHeader, 'ARCA-Android-App');
      final res = await req.close();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw HttpException(
          'Error descargando actualización (HTTP ${res.statusCode}).',
          uri: uri,
        );
      }
      final activeSink = targetFile.openWrite(mode: FileMode.write);
      sink = activeSink;
      var received = 0;
      final total = update.apkSizeBytes > 0
          ? update.apkSizeBytes
          : (res.contentLength > 0 ? res.contentLength : 0);
      var lastNotify = 0;

      await for (final chunk in res) {
        activeSink.add(chunk);
        received += chunk.length;
        final now = DateTime.now().millisecondsSinceEpoch;
        if (now - lastNotify >= 200) {
          lastNotify = now;
          onProgress?.call(received, total);
        }
      }
      await activeSink.flush();
      await activeSink.close();
      sink = null;
      onProgress?.call(received, total > 0 ? total : received);

      final expectedSha = update.sha256Hex;
      if (expectedSha != null && expectedSha.length == 64) {
        late Digest digest;
        final dSink = ChunkedConversionSink<Digest>.withCallback(
          (chunks) => digest = chunks.first,
        );
        final inputSink = sha256.startChunkedConversion(dSink);
        await for (final chunk in targetFile.openRead()) {
          inputSink.add(chunk);
        }
        inputSink.close();
        if (digest.toString().toLowerCase() != expectedSha.toLowerCase()) {
          await targetFile.delete();
          throw const FormatException(
            'El archivo APK descargado no coincide con el hash SHA-256 esperado.',
          );
        }
      }

      if (Platform.isAndroid) {
        await _channel.invokeMethod<bool>(
          'installApk',
          <String, Object?>{'filePath': targetFile.path},
        );
      }
      return targetFile;
    } finally {
      await sink?.close();
      client.close(force: true);
    }
  }
}
