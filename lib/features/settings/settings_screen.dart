import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/storage/document_storage_service.dart';
import '../../core/updates/app_update_service.dart';
import '../../shared/widgets/app_update_dialog.dart';

/// Ajustes básicos, estadísticas locales, mantenimiento del índice y licencia.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appState = AppStateScope.of(context);
    final stats = appState.getStats();

    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          Text(
            'Apariencia',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: RadioGroup<ThemeMode>(
              groupValue: appState.themeMode,
              onChanged: (v) {
                if (v != null) appState.setThemeMode(v);
              },
              child: const Column(
                children: <Widget>[
                  RadioListTile<ThemeMode>(
                    value: ThemeMode.system,
                    title: Text('Seguir tema del sistema'),
                  ),
                  RadioListTile<ThemeMode>(
                    value: ThemeMode.light,
                    title: Text('Modo claro'),
                  ),
                  RadioListTile<ThemeMode>(
                    value: ThemeMode.dark,
                    title: Text('Modo oscuro'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          Text(
            'Tamaño de texto en lectores',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: <Widget>[
                  const Text('A', style: TextStyle(fontSize: 13)),
                  Expanded(
                    child: Slider(
                      value: appState.readerFontScale,
                      min: 0.85,
                      max: 1.6,
                      divisions: 15,
                      label: '${(appState.readerFontScale * 100).round()} %',
                      onChanged: appState.setReaderFontScale,
                    ),
                  ),
                  const Text('A', style: TextStyle(fontSize: 22)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          Text(
            'Base de datos e índice FTS5',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _StatRow('Documentos totales', '${stats.totalDocuments}'),
                  _StatRow('Guías esenciales', '${stats.essentialDocuments}'),
                  _StatRow('Biblioteca personal', '${stats.userDocuments}'),
                  _StatRow('Fragmentos indexados', '${stats.indexedChunks}'),
                  _StatRow(
                    'PDF pendientes de OCR',
                    '${stats.pendingOcrDocuments}',
                  ),
                  _StatRow(
                    'Tamaño registrado',
                    DocumentStorageService.formatBytes(stats.totalBytes),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => context.push('/almacenamiento'),
                    icon: const Icon(Icons.storage_outlined),
                    label: const Text('Ver gestión del almacenamiento'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/paquetes'),
                    icon: const Icon(Icons.inventory_2_outlined),
                    label: const Text('Paquetes y descargas'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: appState.isBusy
                        ? null
                        : () async {
                            final count = await appState.rebuildUserIndexes();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Índice reconstruido ($count documentos de biblioteca).',
                                ),
                              ),
                            );
                          },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reconstruir índice de biblioteca'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      appState.clearSearchHistory();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Historial de búsquedas borrado.'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: const Text('Borrar historial de búsquedas'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          Text(
            'Actualizaciones (GitHub Releases)',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: appState.autoCheckUpdates,
                    title: const Text('Comprobar al iniciar'),
                    subtitle: const Text(
                      'Silencioso sin Internet; nunca bloquea el modo offline.',
                    ),
                    onChanged: appState.setAutoCheckUpdates,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final ctrl =
                          TextEditingController(text: appState.githubRepo);
                      final saved = await showDialog<String>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Repositorio de GitHub'),
                          content: TextField(
                            controller: ctrl,
                            decoration: const InputDecoration(
                              labelText: 'usuario/repositorio',
                              hintText: 'ej. tuusuario/arca',
                            ),
                          ),
                          actions: <Widget>[
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Cancelar'),
                            ),
                            FilledButton(
                              onPressed: () =>
                                  Navigator.pop(context, ctrl.text.trim()),
                              child: const Text('Guardar'),
                            ),
                          ],
                        ),
                      );
                      ctrl.dispose();
                      if (saved == null || !context.mounted) return;
                      if (saved.isNotEmpty &&
                          !AppUpdateService.isValidRepo(saved)) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Formato inválido. Usa "usuario/repositorio".',
                            ),
                          ),
                        );
                        return;
                      }
                      appState.setGithubRepo(saved);
                    },
                    icon: const Icon(Icons.link),
                    label: Text(
                      appState.githubRepo.isEmpty
                          ? 'Configurar repositorio GitHub'
                          : 'Repo: ${appState.githubRepo}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () async {
                      if (!AppUpdateService.isValidRepo(appState.githubRepo)) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Configura primero el repositorio de GitHub (usuario/repo).',
                            ),
                          ),
                        );
                        return;
                      }
                      final update = await appState.checkForAppUpdate();
                      if (!context.mounted) return;
                      if (update == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'No hay actualizaciones nuevas (o sin conexión).',
                            ),
                          ),
                        );
                        return;
                      }
                      await showAppUpdateDialog(context, update);
                    },
                    icon: const Icon(Icons.system_update_alt),
                    label: const Text('Buscar actualizaciones ahora'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          Text(
            'Información y privacidad',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'ARCA · Aplicación offline de conocimiento y emergencia\n'
                'Licencia: GNU GPL v3.0 (GPL-3.0).\n'
                'Sin IA, sin Firebase, sin cuentas, sin publicidad y sin telemetría.',
                style: TextStyle(height: 1.4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          const SizedBox(width: 8),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
