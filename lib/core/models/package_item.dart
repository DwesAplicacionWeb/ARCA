/// Estado del ciclo de vida de un paquete descargable o importado.
enum PackageInstallStatus {
  available('available', 'Disponible'),
  downloading('downloading', 'Descargando'),
  paused('paused', 'Pausado'),
  verifying('verifying', 'Verificando SHA-256'),
  installing('installing', 'Instalando'),
  installed('installed', 'Instalado'),
  error('error', 'Error'),
  updateAvailable('update_available', 'Actualización disponible');

  const PackageInstallStatus(this.value, this.label);

  final String value;
  final String label;

  static PackageInstallStatus fromString(String raw) {
    return PackageInstallStatus.values.firstWhere(
      (s) => s.value == raw.toLowerCase(),
      orElse: () => PackageInstallStatus.available,
    );
  }
}

/// Categorías de paquetes opcionales gestionados por Refugio Offline.
abstract final class PackageCategories {
  static const String encyclopedia = 'Enciclopedia';
  static const String maps = 'Mapas';
  static const String medical = 'Medicina';
  static const String survival = 'Supervivencia';
  static const String agriculture = 'Agricultura';
  static const String electrical = 'Electricidad y mecánica';
  static const String technical = 'Biblioteca técnica';

  static const List<String> all = <String>[
    encyclopedia,
    maps,
    medical,
    survival,
    agriculture,
    electrical,
    technical,
  ];
}

/// Metadatos y estado local de un paquete de contenidos.
class PackageItem {
  const PackageItem({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.version,
    required this.downloadSize,
    required this.installSize,
    required this.source,
    required this.license,
    required this.updatedAt,
    required this.sha256,
    this.downloadUrl,
    this.packageType = 'file',
    this.localPath,
    this.installedVersion,
    this.status = PackageInstallStatus.available,
    this.downloadedBytes = 0,
    this.lastError,
  });

  final String id;
  final String name;
  final String description;
  final String category;
  final String version;
  final int downloadSize;
  final int installSize;
  final String source;
  final String license;
  final String updatedAt;
  final String sha256;
  final String? downloadUrl;

  /// Tipo de paquete: `zim`, `pmtiles`, `pdf`, `epub`, `txt`, `zip` o `file`.
  final String packageType;
  final String? localPath;
  final String? installedVersion;
  final PackageInstallStatus status;
  final int downloadedBytes;
  final String? lastError;

  bool get isInstalled =>
      status == PackageInstallStatus.installed ||
      status == PackageInstallStatus.updateAvailable;

  double get progress {
    if (downloadSize <= 0) return 0.0;
    return (downloadedBytes / downloadSize).clamp(0.0, 1.0);
  }

  /// Espacio total necesario estimado antes de descargar e instalar (con margen de seguridad).
  int get requiredSpaceBytes {
    const safetyMarginBytes = 10 * 1024 * 1024; // 10 MB de margen mínimo
    final remainingDownload =
        (downloadSize - downloadedBytes).clamp(0, downloadSize);
    return remainingDownload + installSize + safetyMarginBytes;
  }

  factory PackageItem.fromMap(Map<String, Object?> map) {
    return PackageItem(
      id: map['id']! as String,
      name: map['name']! as String,
      description: (map['description'] as String?) ?? '',
      category: (map['category'] as String?) ?? PackageCategories.technical,
      version: (map['version'] as String?) ?? '1.0',
      downloadSize: (map['download_size'] as int?) ?? 0,
      installSize: (map['install_size'] as int?) ?? 0,
      source: (map['source'] as String?) ?? 'Fuente no especificada',
      license: (map['license'] as String?) ?? 'No especificada',
      updatedAt: (map['updated_at'] as String?) ?? '',
      sha256: (map['sha256'] as String?) ?? '',
      downloadUrl: map['download_url'] as String?,
      packageType: (map['package_type'] as String?) ?? 'file',
      localPath: map['local_path'] as String?,
      installedVersion: map['installed_version'] as String?,
      status: PackageInstallStatus.fromString(
        (map['status'] as String?) ?? 'available',
      ),
      downloadedBytes: (map['downloaded_bytes'] as int?) ?? 0,
      lastError: map['last_error'] as String?,
    );
  }

  PackageItem copyWith({
    PackageInstallStatus? status,
    int? downloadedBytes,
    String? localPath,
    String? installedVersion,
    String? lastError,
    bool clearError = false,
  }) {
    return PackageItem(
      id: id,
      name: name,
      description: description,
      category: category,
      version: version,
      downloadSize: downloadSize,
      installSize: installSize,
      source: source,
      license: license,
      updatedAt: updatedAt,
      sha256: sha256,
      downloadUrl: downloadUrl,
      packageType: packageType,
      localPath: localPath ?? this.localPath,
      installedVersion: installedVersion ?? this.installedVersion,
      status: status ?? this.status,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}
