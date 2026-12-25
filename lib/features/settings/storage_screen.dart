import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/storage/document_storage_service.dart';
import '../../core/storage/storage_metrics_service.dart';

/// Pantalla de gestión real del almacenamiento local (`StatFs` + desglose por carpeta).
class StorageScreen extends StatefulWidget {
  const StorageScreen({super.key});

  @override
  State<StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends State<StorageScreen> {
  StorageBreakdown? _breakdown;
  bool _loading = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _breakdown == null) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final breakdown = await AppStateScope.of(context).getStorageBreakdown();
    if (!mounted) return;
    setState(() {
      _breakdown = breakdown;
      _loading = false;
    });
  }

  Future<void> _clearTemp() async {
    final freed = await AppStateScope.of(context).clearTemporaryFiles();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          freed > 0
              ? 'Temporales eliminados: ${DocumentStorageService.formatBytes(freed)} liberados.'
              : 'No había archivos temporales para eliminar.',
        ),
      ),
    );
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = _breakdown;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestión del almacenamiento'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
          ),
        ],
      ),
      body: _loading && data == null
          ? const Center(child: CircularProgressIndicator())
          : data == null
              ? const Center(child: Text('No se pudo leer el almacenamiento.'))
              : ListView(
                  padding: const EdgeInsets.all(14),
                  children: <Widget>[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Dispositivo',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (data.hasDeviceStats) ...<Widget>[
                              _RowItem(
                                'Espacio total',
                                DocumentStorageService.formatBytes(
                                  data.totalDeviceBytes,
                                ),
                              ),
                              _RowItem(
                                'Espacio disponible',
                                DocumentStorageService.formatBytes(
                                  data.availableDeviceBytes,
                                ),
                              ),
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                value: ((data.totalDeviceBytes -
                                            data.availableDeviceBytes) /
                                        data.totalDeviceBytes)
                                    .clamp(0.0, 1.0),
                              ),
                            ] else
                              Text(
                                'Métricas globales del disco disponibles en dispositivos Android (StatFs).',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Uso de ARCA',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            _RowItem(
                              'Mapas',
                              DocumentStorageService.formatBytes(data.mapsBytes),
                            ),
                            _RowItem(
                              'Enciclopedias (ZIM)',
                              DocumentStorageService.formatBytes(
                                data.encyclopediasBytes,
                              ),
                            ),
                            _RowItem(
                              'Documentos de biblioteca',
                              DocumentStorageService.formatBytes(
                                data.documentsBytes,
                              ),
                            ),
                            _RowItem(
                              'Otros paquetes',
                              DocumentStorageService.formatBytes(
                                data.packagesBytes,
                              ),
                            ),
                            _RowItem(
                              'Base de datos e índices FTS5',
                              DocumentStorageService.formatBytes(
                                data.indexBytes,
                              ),
                            ),
                            _RowItem(
                              'Archivos temporales / incompletos',
                              DocumentStorageService.formatBytes(data.tempBytes),
                            ),
                            const Divider(height: 18),
                            _RowItem(
                              'Total ocupado por la app',
                              DocumentStorageService.formatBytes(
                                data.totalAppBytes,
                              ),
                              bold: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: data.tempBytes > 0 ? _clearTemp : null,
                      icon: const Icon(Icons.cleaning_services_outlined),
                      label: const Text('Limpiar archivos temporales'),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: () => context.push('/paquetes'),
                      icon: const Icon(Icons.inventory_2_outlined),
                      label: const Text('Gestionar paquetes'),
                    ),
                  ],
                ),
    );
  }
}

class _RowItem extends StatelessWidget {
  const _RowItem(this.label, this.value, {this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 8),
          Text(
            value,
            style: style?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
