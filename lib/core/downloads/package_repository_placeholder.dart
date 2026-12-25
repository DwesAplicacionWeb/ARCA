/// Contrato previsto para la gestión de paquetes descargables (Fase 2).
///
/// En la Fase 1 no se realiza ninguna petición de red ni se simulan descargas.
class PackageMetadata {
  const PackageMetadata({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.version,
    required this.downloadSizeBytes,
    required this.installSizeBytes,
    required this.source,
    required this.license,
    required this.updatedAt,
    required this.sha256,
  });

  final String id;
  final String name;
  final String description;
  final String category;
  final String version;
  final int downloadSizeBytes;
  final int installSizeBytes;
  final String source;
  final String license;
  final String updatedAt;
  final String sha256;
}

abstract interface class PackageRepository {
  Future<List<PackageMetadata>> listAvailablePackages();
}
