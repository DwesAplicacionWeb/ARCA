import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/app_update_dialog.dart';
import '../../shared/widgets/module_card.dart';

/// Pantalla principal con buscador global destacado, acceso a Emergencia y módulos.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _updateCheckStarted = false;
  Timer? _updateCheckTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_updateCheckStarted) {
      _updateCheckStarted = true;
      final appState = AppStateScope.of(context);
      if (appState.autoCheckUpdates && appState.githubRepo.isNotEmpty) {
        _updateCheckTimer = Timer(const Duration(seconds: 1), () async {
          final update = await appState.checkForAppUpdate();
          if (!mounted || update == null) return;
          await showAppUpdateDialog(context, update);
        });
      }
    }
  }

  @override
  void dispose() {
    _updateCheckTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _openSearch([String? rawQuery]) {
    final query = (rawQuery ?? _searchController.text).trim();
    if (query.isEmpty) {
      context.push('/buscar');
      return;
    }
    final encoded = Uri.encodeQueryComponent(query);
    context.push('/buscar?q=$encoded');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appState = AppStateScope.of(context);
    final stats = appState.getStats();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: Image.asset(
                'assets/images/arca_logo.jpg',
                width: 30,
                height: 30,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'ARCA',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Paquetes y descargas',
            onPressed: () => context.push('/paquetes'),
            icon: const Icon(Icons.inventory_2_outlined),
          ),
          IconButton(
            tooltip: 'Ajustes',
            onPressed: () => context.push('/ajustes'),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final crossAxisCount = width < 290 ? 1 : (width >= 600 ? 3 : 2);

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Buscador global destacado
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'BUSCADOR GLOBAL SIN CONEXIÓN',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              color: AppTheme.signalAmber,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _searchController,
                            textInputAction: TextInputAction.search,
                            onSubmitted: _openSearch,
                            decoration: InputDecoration(
                              hintText: 'Buscar guías, manuales, PDF, EPUB…',
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: IconButton(
                                tooltip: 'Buscar',
                                icon: const Icon(Icons.arrow_forward),
                                onPressed: _openSearch,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Acceso rápido a Modo Emergencia
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.emergencyRed,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => context.push('/emergencia'),
                      icon: const Icon(Icons.emergency_outlined),
                      label: const Text(
                        'EMERGENCIA',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Estado local resumido
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: <Widget>[
                      _StatusChip(
                        icon: Icons.offline_pin_outlined,
                        label: 'Modo offline',
                      ),
                      _StatusChip(
                        icon: Icons.description_outlined,
                        label: '${stats.totalDocuments} documentos',
                      ),
                      _StatusChip(
                        icon: Icons.manage_search,
                        label: '${stats.indexedChunks} fragmentos FTS5',
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Cuadrícula de módulos principales
                  GridView(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      mainAxisExtent: 172,
                    ),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: <Widget>[
                      ModuleCard(
                        title: 'Enciclopedia',
                        subtitle: 'Archivos ZIM y Wikipedia',
                        icon: Icons.menu_book_outlined,
                        badgeText: stats.totalDocuments >= 0 &&
                                appState.listZimArchives().isNotEmpty
                            ? '${appState.listZimArchives().length}'
                            : null,
                        onTap: () => context.push('/enciclopedia'),
                      ),
                      ModuleCard(
                        title: 'Mapas',
                        subtitle: 'Cartografía offline de España',
                        icon: Icons.map_outlined,
                        badgeText: appState.listMapRegions().isNotEmpty
                            ? '${appState.listMapRegions().length}'
                            : null,
                        onTap: () => context.push('/mapas'),
                      ),
                      ModuleCard(
                        title: 'Supervivencia',
                        subtitle: 'Agua, refugio y orientación',
                        icon: Icons.forest_outlined,
                        onTap: () => context.push('/supervivencia'),
                      ),
                      ModuleCard(
                        title: 'Medicina y primeros auxilios',
                        subtitle: 'Estructura esencial',
                        icon: Icons.medical_services_outlined,
                        accentColor: AppTheme.emergencyRed,
                        onTap: () => context.push('/medicina'),
                      ),
                      ModuleCard(
                        title: 'Biblioteca',
                        subtitle: 'PDF, EPUB, TXT y colecciones',
                        icon: Icons.library_books_outlined,
                        badgeText: stats.userDocuments > 0
                            ? '${stats.userDocuments}'
                            : null,
                        onTap: () => context.push('/biblioteca'),
                      ),
                      ModuleCard(
                        title: 'Herramientas',
                        subtitle: 'Brújula, GPS, linterna y notas',
                        icon: Icons.handyman_outlined,
                        onTap: () => context.push('/herramientas'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: Icon(
                        Icons.inventory_outlined,
                        color: theme.colorScheme.primary,
                      ),
                      title: const Text(
                        'Despensa y preparación',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Inventario, caducidades FEFO y checklists 72 h',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/despensa'),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: AppTheme.signalAmber),
          const SizedBox(width: 5),
          Text(
            label.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}
