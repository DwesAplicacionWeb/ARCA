import 'dart:convert';

import '../models/package_item.dart';

/// Error controlado al validar un manifiesto `catalog.json`.
class ManifestValidationException implements Exception {
  const ManifestValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Resultado de analizar un manifiesto de catálogo de paquetes.
class PackageManifest {
  const PackageManifest({
    required this.schemaVersion,
    required this.catalogName,
    required this.updatedAt,
    required this.packages,
  });

  final int schemaVersion;
  final String catalogName;
  final String updatedAt;
  final List<PackageItem> packages;
}

/// Valida y parsea manifiestos JSON estáticos sin ejecutar ningún código.
abstract final class ManifestParser {
  static final RegExp _safeIdPattern = RegExp(r'^[a-zA-Z0-9_\-\.]{2,64}$');
  static final RegExp _sha256Pattern = RegExp(r'^[a-fA-F0-9]{64}$');

  static const Set<String> allowedPackageTypes = <String>{
    'zim',
    'pmtiles',
    'pdf',
    'epub',
    'txt',
    'zip',
    'file',
  };

  /// Parsea un `catalog.json` desde texto UTF-8 validando seguridad e integridad.
  static PackageManifest parseJson(
    String rawJson, {
    bool requireHttpsUrls = true,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } catch (e) {
      throw ManifestValidationException('JSON de manifiesto inválido: $e');
    }

    if (decoded is! Map<String, Object?>) {
      throw const ManifestValidationException(
        'El manifiesto debe ser un objeto JSON raíz.',
      );
    }

    final schemaVersion = (decoded['schema_version'] as num?)?.toInt() ?? 1;
    final catalogName =
        (decoded['name'] as String?)?.trim().isNotEmpty == true
            ? (decoded['name']! as String).trim()
            : 'Catálogo local';
    final catalogUpdatedAt = (decoded['updated_at'] as String?)?.trim() ?? '';

    final rawPackages = decoded['packages'];
    if (rawPackages is! List<Object?>) {
      throw const ManifestValidationException(
        'El manifiesto debe incluir una lista "packages".',
      );
    }

    final seenIds = <String>{};
    final items = <PackageItem>[];

    for (var i = 0; i < rawPackages.length; i++) {
      final entry = rawPackages[i];
      if (entry is! Map<String, Object?>) {
        throw ManifestValidationException(
          'La entrada #$i de "packages" no es un objeto válido.',
        );
      }
      final item = _parsePackageEntry(
        entry,
        index: i,
        requireHttpsUrls: requireHttpsUrls,
      );
      if (!seenIds.add(item.id)) {
        throw ManifestValidationException(
          'ID de paquete duplicado en manifiesto: "${item.id}".',
        );
      }
      items.add(item);
    }

    return PackageManifest(
      schemaVersion: schemaVersion,
      catalogName: catalogName,
      updatedAt: catalogUpdatedAt,
      packages: items,
    );
  }

  static PackageItem _parsePackageEntry(
    Map<String, Object?> entry, {
    required int index,
    required bool requireHttpsUrls,
  }) {
    final id = (entry['id'] as String?)?.trim() ?? '';
    if (!_safeIdPattern.hasMatch(id)) {
      throw ManifestValidationException(
        'ID de paquete inválido en entrada #$index: "$id".',
      );
    }

    final name = (entry['name'] as String?)?.trim() ?? '';
    if (name.isEmpty) {
      throw ManifestValidationException(
        'El paquete "$id" debe incluir un nombre.',
      );
    }

    final version = (entry['version'] as String?)?.trim() ?? '';
    if (version.isEmpty) {
      throw ManifestValidationException(
        'El paquete "$id" debe incluir una versión.',
      );
    }

    final downloadSize = (entry['download_size'] as num?)?.toInt() ?? -1;
    final installSize = (entry['install_size'] as num?)?.toInt() ?? downloadSize;
    if (downloadSize <= 0 || installSize < 0) {
      throw ManifestValidationException(
        'El paquete "$id" tiene tamaños inválidos.',
      );
    }

    final sha256 = (entry['sha256'] as String?)?.trim().toLowerCase() ?? '';
    if (!_sha256Pattern.hasMatch(sha256)) {
      throw ManifestValidationException(
        'El paquete "$id" debe incluir un hash SHA-256 válido (64 caracteres hexadecimales).',
      );
    }

    final rawUrl = (entry['download_url'] ?? entry['url']) as String?;
    final url = rawUrl?.trim();
    if (url != null && url.isNotEmpty) {
      final uri = Uri.tryParse(url);
      if (uri == null || !uri.hasAuthority) {
        throw ManifestValidationException(
          'URL de descarga inválida en "$id": "$url".',
        );
      }
      if (requireHttpsUrls && uri.scheme.toLowerCase() != 'https') {
        throw ManifestValidationException(
          'Solo se permiten descargas mediante HTTPS (paquete "$id").',
        );
      }
    }

    final rawType = ((entry['package_type'] ?? entry['type']) as String?)
            ?.trim()
            .toLowerCase() ??
        'file';
    final packageType =
        allowedPackageTypes.contains(rawType) ? rawType : 'file';

    return PackageItem(
      id: id,
      name: name,
      description: (entry['description'] as String?)?.trim() ?? '',
      category:
          (entry['category'] as String?)?.trim().isNotEmpty == true
              ? (entry['category']! as String).trim()
              : PackageCategories.technical,
      version: version,
      downloadSize: downloadSize,
      installSize: installSize,
      source: (entry['source'] as String?)?.trim().isNotEmpty == true
          ? (entry['source']! as String).trim()
          : 'No especificada',
      license: (entry['license'] as String?)?.trim().isNotEmpty == true
          ? (entry['license']! as String).trim()
          : 'No especificada',
      updatedAt: (entry['updated_at'] as String?)?.trim() ?? '',
      sha256: sha256,
      downloadUrl: (url != null && url.isNotEmpty) ? url : null,
      packageType: packageType,
    );
  }
}
