import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/storage/document_storage_service.dart';
import '../../core/updates/app_update_service.dart';

/// Diálogo reutilizable para ofrecer y descargar una actualización desde GitHub Releases.
Future<void> showAppUpdateDialog(
  BuildContext context,
  AppUpdateInfo update,
) async {
  final appState = AppStateScope.of(context);
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _AppUpdateDialogContent(
      appState: appState,
      update: update,
    ),
  );
}

class _AppUpdateDialogContent extends StatefulWidget {
  const _AppUpdateDialogContent({
    required this.appState,
    required this.update,
  });

  final AppState appState;
  final AppUpdateInfo update;

  @override
  State<_AppUpdateDialogContent> createState() =>
      _AppUpdateDialogContentState();
}

class _AppUpdateDialogContentState extends State<_AppUpdateDialogContent> {
  bool _downloading = false;
  int _received = 0;
  int _total = 0;
  String? _error;

  Future<void> _startUpdate() async {
    setState(() {
      _downloading = true;
      _error = null;
      _total = widget.update.apkSizeBytes;
    });
    try {
      await widget.appState.updateService.downloadAndInstallApk(
        update: widget.update,
        storageMetrics: widget.appState.storageMetrics,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _received = received;
            _total = total;
          });
        },
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final update = widget.update;
    final progress = _total > 0 ? (_received / _total).clamp(0.0, 1.0) : null;

    return AlertDialog(
      title: Text('Nueva versión ${update.latestTag}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Versión instalada: ${update.currentVersion}\n'
              'Archivo: ${update.apkName} (${DocumentStorageService.formatBytes(update.apkSizeBytes)})',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (update.releaseNotes.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                update.releaseNotes,
                maxLines: 10,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (_downloading) ...<Widget>[
              const SizedBox(height: 12),
              LinearProgressIndicator(value: progress),
              const SizedBox(height: 4),
              Text(
                'Descargando: ${DocumentStorageService.formatBytes(_received)}'
                '${_total > 0 ? ' / ${DocumentStorageService.formatBytes(_total)}' : ''}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
            if (_error != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _downloading ? null : () => Navigator.pop(context),
          child: const Text('Más tarde'),
        ),
        FilledButton(
          onPressed: _downloading ? null : _startUpdate,
          child: Text(_downloading ? 'Descargando…' : 'Actualizar'),
        ),
      ],
    );
  }
}
