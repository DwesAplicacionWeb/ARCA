import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/downloads/download_manager.dart';
import '../../core/models/package_item.dart';
import '../../core/storage/document_storage_service.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/empty_state_view.dart';

/// Gestor de contenidos descargables, manifiestos `catalog.json` e importación local.
class PackagesScreen extends StatefulWidget {
  const PackagesScreen({super.key});

  @override
  State<PackagesScreen> createState() => _PackagesScreenState();
}

class _PackagesScreenState extends State<PackagesScreen> {
  String? _selectedCategory;
  bool _installedOnly = false;
  bool _isLoadingCatalog = false;

  Future<void> _loadRemoteCatalogDialog() async {
    final appState = AppStateScope.of(context);
    final controller = TextEditingController(text: appState.manifestUrl);
    final url = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cargar catálogo HTTPS'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Introduce la URL HTTPS de un manifiesto catalog.json estático '
              '(por ejemplo, alojado en GitHub Releases o GitHub Pages).',
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'URL HTTPS del manifiesto',
                hintText: 'https://ejemplo.org/catalog.json',
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Cargar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (url == null || url.isEmpty || !mounted) return;

    setState(() => _isLoadingCatalog = true);
    try {
      final manifest = await appState.refreshManifestFromUrl(url);
      if (!mounted) return;
      _showMessage(
        'Catálogo "${manifest.catalogName}" cargado (${manifest.packages.length} paquetes).',
      );
    } catch (e) {
      if (!mounted) return;
      _showMessage('$e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingCatalog = false);
      }
    }
  }

  Future<void> _importLocalCatalog() async {
    final appState = AppStateScope.of(context);
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Seleccionar manifiesto catalog.json',
      type: FileType.custom,
      allowedExtensions: const <String>['json'],
    );
    if (picked == null || picked.path == null || !mounted) return;

    setState(() => _isLoadingCatalog = true);
    try {
      final manifest = await appState.importManifestFromFile(picked.path!);
      if (!mounted) return;
      _showMessage(
        'Manifiesto local "${manifest.catalogName}" importado (${manifest.packages.length} paquetes).',
      );
    } catch (e) {
      if (!mounted) return;
      _showMessage('$e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingCatalog = false);
      }
    }
  }

  Future<void> _importExternalPackage() async {
    final appState = AppStateScope.of(context);
    final category = await _askCategoryDialog();
    if (category == null || !mounted) return;

    final picked = await FilePicker.pickFile(
      dialogTitle: 'Importar paquete (.zim, .pmtiles, .zip, .pdf, .epub, .txt)',
      type: FileType.any,
    );
    if (picked == null || picked.path == null || !mounted) return;

    try {
      final pkg = await appState.importExternalPackage(
        sourcePath: picked.path!,
        originalFilename: picked.name,
        category: category,
      );
      if (!mounted) return;
      _showMessage('Paquete "${pkg.name}" importado correctamente.');
    } catch (e) {
      if (!mounted) return;
      _showMessage('$e');
    }
  }

  Future<String?> _askCategoryDialog() async {
    var current = PackageCategories.technical;
    return showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Categoría del paquete'),
          content: SingleChildScrollView(
            child: RadioGroup<String>(
              groupValue: current,
              onChanged: (value) {
                if (value != null) {
                  setDialogState(() => current = value);
                }
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: PackageCategories.all
                    .map(
                      (cat) => RadioListTile<String>(
                        value: cat,
                        dense: true,
                        title: Text(cat),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, current),
              child: const Text('Continuar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _startOrResume(PackageItem pkg) async {
    final appState = AppStateScope.of(context);
    try {
      await appState.startOrResumePackageDownload(pkg.id);
    } on DownloadManagerException catch (e) {
      if (!mounted) return;
      _showMessage(e.message);
    } catch (e) {
      if (!mounted) return;
      _showMessage('Error en la descarga: $e');
    }
  }

  Future<void> _confirmUninstall(PackageItem pkg) async {
    final appState = AppStateScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar paquete'),
        content: Text(
          'Se eliminará "${pkg.name}" del dispositivo sin afectar a otros paquetes.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.emergencyRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await appState.uninstallPackage(pkg.id);
      if (mounted) _showMessage('Paquete "${pkg.name}" eliminado.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final packages = appState.listPackages(
      category: _selectedCategory,
      installedOnly: _installedOnly,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Paquetes y descargas'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Almacenamiento',
            icon: const Icon(Icons.storage_outlined),
            onPressed: () => context.push('/almacenamiento'),
          ),
          PopupMenuButton<String>(
            tooltip: 'Opciones de catálogo',
            onSelected: (value) {
              switch (value) {
                case 'remote':
                  _loadRemoteCatalogDialog();
                case 'local_manifest':
                  _importLocalCatalog();
                case 'import_file':
                  _importExternalPackage();
              }
            },
            itemBuilder: (context) => const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'remote',
                child: Text('Cargar catalog.json (HTTPS)'),
              ),
              PopupMenuItem<String>(
                value: 'local_manifest',
                child: Text('Importar catalog.json local'),
              ),
              PopupMenuItem<String>(
                value: 'import_file',
                child: Text('Importar paquete externo'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (_isLoadingCatalog) const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: _isLoadingCatalog ? null : _loadRemoteCatalogDialog,
                  icon: const Icon(Icons.cloud_download_outlined, size: 18),
                  label: const Text('Catálogo HTTPS'),
                ),
                OutlinedButton.icon(
                  onPressed: _isLoadingCatalog ? null : _importLocalCatalog,
                  icon: const Icon(Icons.file_open_outlined, size: 18),
                  label: const Text('Manifiesto local'),
                ),
                OutlinedButton.icon(
                  onPressed: _isLoadingCatalog ? null : _importExternalPackage,
                  icon: const Icon(Icons.usb_outlined, size: 18),
                  label: const Text('Importar archivo'),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: const Text('Instalados'),
                    selected: _installedOnly,
                    onSelected: (v) => setState(() => _installedOnly = v),
                  ),
                ),
                ...PackageCategories.all.map(
                  (cat) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(cat),
                      selected: _selectedCategory == cat,
                      onSelected: (v) => setState(
                        () => _selectedCategory = v ? cat : null,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: packages.isEmpty
                ? EmptyStateView(
                    icon: Icons.inventory_2_outlined,
                    title: 'No hay paquetes cargados',
                    description:
                        'Refugio Offline no descarga archivos grandes automáticamente.\n'
                        'Carga un manifiesto catalog.json (HTTPS o local) o importa '
                        'un archivo externo (.zim, .pmtiles, .pdf, .epub, .txt).',
                    actionLabel: 'Cargar catalog.json (HTTPS)',
                    onAction: _loadRemoteCatalogDialog,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: packages.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final pkg = packages[index];
                      return _PackageCard(
                        package: pkg,
                        onDownload: () => _startOrResume(pkg),
                        onPause: () => appState.pausePackageDownload(pkg.id),
                        onCancelIncomplete: () =>
                            appState.cancelIncompletePackageDownload(pkg.id),
                        onUninstall: () => _confirmUninstall(pkg),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _PackageCard extends StatelessWidget {
  const _PackageCard({
    required this.package,
    required this.onDownload,
    required this.onPause,
    required this.onCancelIncomplete,
    required this.onUninstall,
  });

  final PackageItem package;
  final VoidCallback onDownload;
  final VoidCallback onPause;
  final VoidCallback onCancelIncomplete;
  final VoidCallback onUninstall;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final downloadText = DocumentStorageService.formatBytes(package.downloadSize);
    final installText = DocumentStorageService.formatBytes(package.installSize);
    final isDownloading = package.status == PackageInstallStatus.downloading;
    final isPaused = package.status == PackageInstallStatus.paused;
    final isVerifying = package.status == PackageInstallStatus.verifying ||
        package.status == PackageInstallStatus.installing;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Text(
                    package.name,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: package.isInstalled
                        ? theme.colorScheme.primaryContainer
                        : theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    package.status.label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (package.description.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                package.description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: <Widget>[
                Text('Categoría: ${package.category}',
                    style: theme.textTheme.labelSmall),
                Text('Versión: ${package.version}',
                    style: theme.textTheme.labelSmall),
                Text('Descarga: $downloadText',
                    style: theme.textTheme.labelSmall),
                Text('Espacio: $installText',
                    style: theme.textTheme.labelSmall),
                Text('Fuente: ${package.source}',
                    style: theme.textTheme.labelSmall),
                Text('Licencia: ${package.license}',
                    style: theme.textTheme.labelSmall),
                if (package.updatedAt.isNotEmpty)
                  Text('Actualizado: ${package.updatedAt}',
                      style: theme.textTheme.labelSmall),
              ],
            ),
            if (isDownloading || isPaused || isVerifying) ...<Widget>[
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: isVerifying ? null : package.progress,
              ),
              const SizedBox(height: 4),
              Text(
                isVerifying
                    ? package.status.label
                    : '${DocumentStorageService.formatBytes(package.downloadedBytes)} / $downloadText (${(package.progress * 100).round()} %)',
                style: theme.textTheme.labelSmall,
              ),
            ],
            if (package.lastError != null &&
                package.lastError!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                package.lastError!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                if (package.status == PackageInstallStatus.available ||
                    package.status == PackageInstallStatus.error)
                  if (package.downloadUrl != null)
                    FilledButton.icon(
                      onPressed: onDownload,
                      icon: const Icon(Icons.download, size: 18),
                      label: const Text('Descargar'),
                    ),
                if (package.status == PackageInstallStatus.updateAvailable)
                  FilledButton.icon(
                    onPressed: onDownload,
                    icon: const Icon(Icons.system_update_alt, size: 18),
                    label: const Text('Actualizar'),
                  ),
                if (isDownloading)
                  OutlinedButton.icon(
                    onPressed: onPause,
                    icon: const Icon(Icons.pause, size: 18),
                    label: const Text('Pausar'),
                  ),
                if (isPaused)
                  FilledButton.icon(
                    onPressed: onDownload,
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: const Text('Reanudar'),
                  ),
                if (isDownloading || isPaused || package.downloadedBytes > 0)
                  if (!package.isInstalled)
                    TextButton.icon(
                      onPressed: onCancelIncomplete,
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Borrar incompleto'),
                    ),
                if (package.isInstalled)
                  OutlinedButton.icon(
                    onPressed: onUninstall,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Desinstalar'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
