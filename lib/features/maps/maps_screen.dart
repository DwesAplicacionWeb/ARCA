import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/maps/gpx_parser_service.dart';
import '../../core/maps/offline_location_service.dart';
import '../../core/maps/pmtiles_style_builder.dart';
import '../../core/maps/spain_regions.dart';
import '../../core/models/map_models.dart';
import '../../core/storage/document_storage_service.dart';
import '../../shared/widgets/empty_state_view.dart';

/// Módulo de cartografía offline basada en MapLibre + archivos locales `.pmtiles`.
class MapsScreen extends StatefulWidget {
  const MapsScreen({super.key});

  @override
  State<MapsScreen> createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen> {
  int _tabIndex = 0; // 0: Visor, 1: Regiones, 2: Favoritos, 3: GPX
  MapRegionItem? _activeRegion;
  MapLibreMapController? _mapController;
  GlEsInfo? _glEsInfo;
  bool _isLocating = false;
  String? _statusNote;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_glEsInfo == null) {
      _checkGlEs();
    }
    if (_activeRegion == null) {
      final regions = AppStateScope.of(context).listMapRegions();
      if (regions.isNotEmpty) {
        _activeRegion = regions.first;
      }
    }
  }

  @override
  void dispose() {
    _mapController = null;
    super.dispose();
  }

  Future<void> _checkGlEs() async {
    final info =
        await AppStateScope.of(context).locationService.checkOpenGlEsSupport();
    if (!mounted) return;
    setState(() => _glEsInfo = info);
  }

  Future<void> _importPmTiles([SpainRegionDef? regionHint]) async {
    final appState = AppStateScope.of(context);
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Seleccionar mapa offline (.pmtiles)',
      type: FileType.any,
    );
    if (picked == null || picked.path == null || !mounted) return;
    if (!picked.name.toLowerCase().endsWith('.pmtiles')) {
      _showMessage('Selecciona un archivo con extensión .pmtiles.');
      return;
    }

    try {
      final region = await appState.addMapRegionFromFile(
        sourcePath: picked.path!,
        originalFilename: picked.name,
        regionHint: regionHint,
      );
      if (!mounted) return;
      setState(() {
        _activeRegion = region;
        _tabIndex = 0;
      });
      _showMessage('Mapa "${region.name}" importado.');
    } catch (e) {
      if (!mounted) return;
      _showMessage('$e');
    }
  }

  Future<void> _importGpx() async {
    final appState = AppStateScope.of(context);
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Seleccionar ruta (.gpx)',
      type: FileType.any,
    );
    if (picked == null || picked.path == null || !mounted) return;
    if (!picked.name.toLowerCase().endsWith('.gpx')) {
      _showMessage('Selecciona un archivo con extensión .gpx.');
      return;
    }

    try {
      final track = await appState.importGpxFile(
        sourcePath: picked.path!,
        originalFilename: picked.name,
      );
      if (!mounted) return;
      _showMessage(
        'Ruta "${track.name}" importada (${track.distanceKm.toStringAsFixed(2)} km).',
      );
      await _renderGpxOnMap(track);
    } catch (e) {
      if (!mounted) return;
      _showMessage('No se pudo importar la ruta GPX: $e');
    }
  }

  Future<void> _centerOnOfflineGps() async {
    setState(() {
      _isLocating = true;
      _statusNote = 'Buscando señal GPS sin conexión (puede tardar en frío)…';
    });
    try {
      final pos = await AppStateScope.of(context)
          .locationService
          .getCurrentOfflinePosition();
      if (!mounted) return;
      setState(() {
        _statusNote =
            'GPS: ${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}'
            ' · Precisión ±${pos.accuracy.toStringAsFixed(0)} m';
      });
      await _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(LatLng(pos.latitude, pos.longitude), 14),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _statusNote = '$e');
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _addFavoriteDialog() async {
    final appState = AppStateScope.of(context);
    final nameCtrl = TextEditingController();
    final latCtrl = TextEditingController(
      text: (_activeRegion?.centerLat ?? 42.6954).toStringAsFixed(5),
    );
    final lngCtrl = TextEditingController(
      text: (_activeRegion?.centerLng ?? -1.6761).toStringAsFixed(5),
    );
    final noteCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Guardar ubicación'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Nombre'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: latCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(signed: true, decimal: true),
                decoration: const InputDecoration(labelText: 'Latitud'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: lngCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(signed: true, decimal: true),
                decoration: const InputDecoration(labelText: 'Longitud'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Nota opcional'),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (saved ?? false) {
      final lat = double.tryParse(latCtrl.text.trim().replaceAll(',', '.'));
      final lng = double.tryParse(lngCtrl.text.trim().replaceAll(',', '.'));
      final name = nameCtrl.text.trim();
      if (name.isNotEmpty && lat != null && lng != null) {
        appState.addMapFavorite(
          name: name,
          latitude: lat,
          longitude: lng,
          note: noteCtrl.text.trim(),
        );
      } else if (mounted) {
        _showMessage('Introduce nombre y coordenadas numéricas válidas.');
      }
    }

    nameCtrl.dispose();
    latCtrl.dispose();
    lngCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _onStyleLoaded() async {
    final controller = _mapController;
    if (controller == null) return;
    final favorites = AppStateScope.of(context).listMapFavorites();
    if (favorites.isNotEmpty) {
      final geoJson = <String, dynamic>{
        'type': 'FeatureCollection',
        'features': favorites
            .map(
              (f) => <String, dynamic>{
                'type': 'Feature',
                'properties': <String, dynamic>{'name': f.name},
                'geometry': <String, dynamic>{
                  'type': 'Point',
                  'coordinates': <double>[f.longitude, f.latitude],
                },
              },
            )
            .toList(),
      };
      try {
        await controller.addGeoJsonSource('refugio_favs', geoJson);
        await controller.addCircleLayer(
          'refugio_favs',
          'refugio_favs_layer',
          const CircleLayerProperties(
            circleRadius: 7,
            circleColor: '#B3261E',
            circleStrokeColor: '#FFFFFF',
            circleStrokeWidth: 2,
          ),
        );
      } catch (_) {}
    }
  }

  Future<void> _renderGpxOnMap(GpxTrackItem track) async {
    final controller = _mapController;
    if (controller == null) return;
    if (!File(track.filePath).existsSync()) return;

    final parsed = await GpxParserService.parseFile(track.filePath);
    final sourceId = 'gpx_${track.id}';
    final layerId = 'gpx_layer_${track.id}';
    try {
      await controller.addGeoJsonSource(sourceId, parsed.geoJson);
      await controller.addLineLayer(
        sourceId,
        layerId,
        const LineLayerProperties(
          lineColor: '#1B5E20',
          lineWidth: 3.5,
        ),
      );
      if (parsed.startLat != null && parsed.startLng != null) {
        await controller.animateCamera(
          CameraUpdate.newLatLngZoom(
            LatLng(parsed.startLat!, parsed.startLng!),
            12,
          ),
        );
      }
      setState(() => _tabIndex = 0);
    } catch (_) {}
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final regions = appState.listMapRegions();
    final favorites = appState.listMapFavorites();
    final tracks = appState.listGpxTracks();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mapas offline'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Descargar paquetes',
            icon: const Icon(Icons.inventory_2_outlined),
            onPressed: () => context.push('/paquetes'),
          ),
          IconButton(
            tooltip: 'Importar .pmtiles',
            icon: const Icon(Icons.add_location_alt_outlined),
            onPressed: _importPmTiles,
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  ChoiceChip(
                    label: const Text('Visor'),
                    selected: _tabIndex == 0,
                    onSelected: (_) => setState(() => _tabIndex = 0),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text('Regiones (${regions.length})'),
                    selected: _tabIndex == 1,
                    onSelected: (_) => setState(() => _tabIndex = 1),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text('Favoritos (${favorites.length})'),
                    selected: _tabIndex == 2,
                    onSelected: (_) => setState(() => _tabIndex = 2),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text('GPX (${tracks.length})'),
                    selected: _tabIndex == 3,
                    onSelected: (_) => setState(() => _tabIndex = 3),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: switch (_tabIndex) {
              1 => _buildRegionsTab(regions, appState),
              2 => _buildFavoritesTab(favorites, appState),
              3 => _buildGpxTab(tracks, appState),
              _ => _buildViewerTab(regions),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildViewerTab(List<MapRegionItem> regions) {
    final gl = _glEsInfo;
    if (gl != null && !gl.supportsMapLibre) {
      return EmptyStateView(
        icon: Icons.warning_amber_outlined,
        title: 'GPU sin soporte OpenGL ES 3.0',
        description:
            'Este dispositivo reporta OpenGL ES ${gl.label}. MapLibre requiere '
            'OpenGL ES 3.0 o superior para renderizar mapas vectoriales offline.',
      );
    }

    final region = _activeRegion ?? (regions.isNotEmpty ? regions.first : null);
    if (region == null) {
      return EmptyStateView(
        icon: Icons.map_outlined,
        title: 'Sin mapas instalados',
        description:
            'La app no incluye mapas pesados por defecto. Descarga un paquete '
            '.pmtiles por CCAA desde «Paquetes» o importa un archivo local.',
        actionLabel: 'Importar .pmtiles local',
        onAction: _importPmTiles,
      );
    }

    if (!File(region.filePath).existsSync()) {
      return EmptyStateView(
        icon: Icons.broken_image_outlined,
        title: 'Archivo de mapa no encontrado',
        description: 'No se encontró ${region.filePath} en el dispositivo.',
        actionLabel: 'Importar .pmtiles',
        onAction: _importPmTiles,
      );
    }

    final styleJson = PmTilesStyleBuilder.buildOfflineStyleJson(region.filePath);

    return Stack(
      children: <Widget>[
        MapLibreMap(
          key: ValueKey<String>(region.filePath),
          styleString: styleJson,
          initialCameraPosition: CameraPosition(
            target: LatLng(region.centerLat, region.centerLng),
            zoom: region.defaultZoom,
          ),
          compassEnabled: true,
          myLocationEnabled: false,
          onMapCreated: (controller) => _mapController = controller,
          onStyleLoadedCallback: _onStyleLoaded,
        ),
        if (_statusNote != null)
          Positioned(
            top: 8,
            left: 8,
            right: 8,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Text(
                  _statusNote!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          ),
        Positioned(
          left: 8,
          bottom: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '${region.name} · ${region.attribution}',
              style: const TextStyle(fontSize: 10, color: Colors.black87),
            ),
          ),
        ),
        Positioned(
          right: 12,
          bottom: 12,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              FloatingActionButton.small(
                heroTag: 'gps_btn',
                tooltip: 'Ubicación GPS offline',
                onPressed: _isLocating ? null : _centerOnOfflineGps,
                child: _isLocating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'fav_btn',
                tooltip: 'Guardar ubicación',
                onPressed: _addFavoriteDialog,
                child: const Icon(Icons.bookmark_add_outlined),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRegionsTab(List<MapRegionItem> installed, AppState appState) {
    final installedIds = installed.map((r) => r.id).toSet();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        if (installed.isNotEmpty) ...<Widget>[
          Text(
            'Instaladas en este dispositivo',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 6),
          ...installed.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  leading: const Icon(Icons.map),
                  title: Text(r.name),
                  subtitle: Text(
                    '${DocumentStorageService.formatBytes(r.fileSize)} · ${r.sourceName}',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () {
                      appState.removeMapRegion(r.id);
                      if (_activeRegion?.id == r.id) {
                        setState(() => _activeRegion = null);
                      }
                    },
                  ),
                  onTap: () => setState(() {
                    _activeRegion = r;
                    _tabIndex = 0;
                  }),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        Text(
          'Regiones de España (importar .pmtiles)',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 6),
        ...kSpainRegions.map(
          (reg) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Card(
              child: ListTile(
                dense: true,
                leading: Icon(
                  installedIds.contains(reg.id)
                      ? Icons.check_circle_outline
                      : Icons.public,
                ),
                title: Text(reg.name),
                subtitle: Text(
                  reg.priority ? 'Región prioritaria inicial' : 'España',
                ),
                trailing: TextButton(
                  onPressed: () => _importPmTiles(reg),
                  child: const Text('Importar'),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFavoritesTab(
    List<MapFavoriteItem> favorites,
    AppState appState,
  ) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(10),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _addFavoriteDialog,
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Guardar nueva ubicación'),
            ),
          ),
        ),
        Expanded(
          child: favorites.isEmpty
              ? const EmptyStateView(
                  icon: Icons.place_outlined,
                  title: 'Sin ubicaciones favoritas',
                  description:
                      'Guarda refugios, fuentes o puntos de encuentro con coordenadas GPS.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: favorites.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final fav = favorites[index];
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.place),
                        title: Text(fav.name),
                        subtitle: Text(
                          '${fav.latitude.toStringAsFixed(5)}, ${fav.longitude.toStringAsFixed(5)}'
                          '${fav.note.isNotEmpty ? '\n${fav.note}' : ''}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => appState.deleteMapFavorite(fav.id),
                        ),
                        onTap: () async {
                          setState(() => _tabIndex = 0);
                          await _mapController?.animateCamera(
                            CameraUpdate.newLatLngZoom(
                              LatLng(fav.latitude, fav.longitude),
                              14,
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildGpxTab(List<GpxTrackItem> tracks, AppState appState) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(10),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _importGpx,
              icon: const Icon(Icons.route_outlined),
              label: const Text('Importar ruta GPX'),
            ),
          ),
        ),
        Expanded(
          child: tracks.isEmpty
              ? const EmptyStateView(
                  icon: Icons.route_outlined,
                  title: 'Sin rutas GPX importadas',
                  description:
                      'Importa archivos .gpx para visualizar caminos y tracks sobre tus mapas offline.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: tracks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final trk = tracks[index];
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.route),
                        title: Text(trk.name),
                        subtitle: Text(
                          '${trk.distanceKm.toStringAsFixed(2)} km · ${trk.pointCount} puntos',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => appState.deleteGpxTrack(trk.id),
                        ),
                        onTap: () => _renderGpxOnMap(trk),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
