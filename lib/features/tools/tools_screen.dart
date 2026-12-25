import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_compass_v2/flutter_compass_v2.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torch_light/torch_light.dart';

import '../../app/app_state.dart';
import '../../core/models/tools_models.dart';
import '../../core/tools/unit_converter.dart';
import '../../shared/widgets/empty_state_view.dart';

/// Herramientas offline: Brújula, GPS, Linterna, Conversor y Notas locales.
class ToolsScreen extends StatefulWidget {
  const ToolsScreen({super.key});

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  int _tabIndex = 0; // 0: Brújula, 1: GPS, 2: Linterna, 3: Conversor, 4: Notas

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Herramientas offline'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Despensa y preparación',
            icon: const Icon(Icons.inventory_outlined),
            onPressed: () => context.push('/despensa'),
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
                  _TabChip(
                    label: 'Brújula',
                    icon: Icons.explore_outlined,
                    selected: _tabIndex == 0,
                    onTap: () => setState(() => _tabIndex = 0),
                  ),
                  const SizedBox(width: 6),
                  _TabChip(
                    label: 'GPS',
                    icon: Icons.my_location,
                    selected: _tabIndex == 1,
                    onTap: () => setState(() => _tabIndex = 1),
                  ),
                  const SizedBox(width: 6),
                  _TabChip(
                    label: 'Linterna',
                    icon: Icons.flashlight_on_outlined,
                    selected: _tabIndex == 2,
                    onTap: () => setState(() => _tabIndex = 2),
                  ),
                  const SizedBox(width: 6),
                  _TabChip(
                    label: 'Conversor',
                    icon: Icons.swap_horiz,
                    selected: _tabIndex == 3,
                    onTap: () => setState(() => _tabIndex = 3),
                  ),
                  const SizedBox(width: 6),
                  _TabChip(
                    label: 'Notas',
                    icon: Icons.note_alt_outlined,
                    selected: _tabIndex == 4,
                    onTap: () => setState(() => _tabIndex = 4),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: switch (_tabIndex) {
              1 => const _GpsTab(),
              2 => const _TorchTab(),
              3 => const _ConverterTab(),
              4 => const _NotesTab(),
              _ => const _CompassTab(),
            },
          ),
        ],
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      avatar: Icon(icon, size: 16),
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

// --- 1. BRÚJULA ---

class _CompassTab extends StatefulWidget {
  const _CompassTab();

  @override
  State<_CompassTab> createState() => _CompassTabState();
}

class _CompassTabState extends State<_CompassTab> {
  StreamSubscription<CompassEvent>? _sub;
  double? _heading;
  double? _accuracy;
  bool _hasSensor = true;
  bool _receivedEvent = false;

  @override
  void initState() {
    super.initState();
    final stream = FlutterCompass.events;
    if (stream == null) {
      _hasSensor = false;
      return;
    }
    _sub = stream.listen(
      (event) {
        if (!mounted) return;
        setState(() {
          _receivedEvent = true;
          _heading = event.heading;
          _accuracy = event.accuracy;
          _hasSensor = event.heading != null;
        });
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _hasSensor = false);
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  String _cardinal(double deg) {
    const dirs = <String>['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
    final normalized = (deg % 360 + 360) % 360;
    final idx = ((normalized + 22.5) / 45).floor() % 8;
    return dirs[idx];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!_hasSensor) {
      return const EmptyStateView(
        icon: Icons.explore_off_outlined,
        title: 'Magnetómetro no disponible',
        description:
            'Este dispositivo no dispone de sensor magnético (brújula) o no '
            'está accesible. Puedes orientarte con referencias del terreno o GPS.',
      );
    }

    final heading = _heading;
    if (!_receivedEvent || heading == null) {
      return const EmptyStateView(
        icon: Icons.explore_outlined,
        title: 'Esperando lectura del sensor…',
        description:
            'Si no aparece el rumbo en unos segundos, es posible que el '
            'dispositivo carezca de magnetómetro.',
      );
    }

    final normalized = (heading % 360 + 360) % 360;
    final needsCalibration = _accuracy != null && _accuracy! > 25;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: <Widget>[
            Text(
              '${normalized.toStringAsFixed(0)}° ${_cardinal(normalized)}',
              style: theme.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 18),
            Transform.rotate(
              angle: -normalized * (math.pi / 180.0),
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: theme.colorScheme.primary,
                    width: 3,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      'N',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: theme.colorScheme.error,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Icon(
                      Icons.navigation,
                      size: 64,
                      color: theme.colorScheme.error,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              needsCalibration
                  ? 'Calibración recomendada: mueve el teléfono describiendo un 8 lejos de objetos metálicos.'
                  : 'Aléjalo de imanes, altavoces o estructuras metálicas para mejorar la precisión.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: needsCalibration
                    ? theme.colorScheme.error
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- 2. GPS OFFLINE ---

class _GpsTab extends StatefulWidget {
  const _GpsTab();

  @override
  State<_GpsTab> createState() => _GpsTabState();
}

class _GpsTabState extends State<_GpsTab> {
  Position? _position;
  bool _loading = false;
  String? _error;

  Future<void> _fetchGps() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final pos = await AppStateScope.of(context)
          .locationService
          .getCurrentOfflinePosition();
      if (!mounted) return;
      setState(() {
        _position = pos;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _saveFavorite(Position pos) async {
    final ctrl = TextEditingController();
    final appState = AppStateScope.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Guardar ubicación'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nombre del lugar',
            hintText: 'Ej.: Fuente, refugio, punto de encuentro',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctrl.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty || !mounted) return;
    appState.addMapFavorite(
      name: name,
      latitude: pos.latitude,
      longitude: pos.longitude,
      altitude: pos.altitude,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Ubicación "$name" guardada en Mapas.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pos = _position;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: <Widget>[
        FilledButton.icon(
          onPressed: _loading ? null : _fetchGps,
          icon: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.my_location),
          label: Text(
            _loading ? 'Obteniendo señal GPS…' : 'Obtener coordenadas offline',
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Usa el chip GPS hardware (LocationManager) sin Google Play Services. '
          'Sin Internet (A-GPS), la primera fijación en exterior con cielo despejado puede tardar 30–120 s.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        ],
        if (pos != null) ...<Widget>[
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Latitud: ${pos.latitude.toStringAsFixed(6)}'),
                  Text('Longitud: ${pos.longitude.toStringAsFixed(6)}'),
                  Text('Altitud: ${pos.altitude.toStringAsFixed(1)} m'),
                  Text('Precisión estimada: ±${pos.accuracy.toStringAsFixed(1)} m'),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: <Widget>[
                      OutlinedButton.icon(
                        onPressed: () {
                          final text =
                              '${pos.latitude.toStringAsFixed(6)}, ${pos.longitude.toStringAsFixed(6)}';
                          Clipboard.setData(ClipboardData(text: text));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Coordenadas copiadas.'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy, size: 18),
                        label: const Text('Copiar'),
                      ),
                      FilledButton.icon(
                        onPressed: () => _saveFavorite(pos),
                        icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                        label: const Text('Guardar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// --- 3. LINTERNA ---

class _TorchTab extends StatefulWidget {
  const _TorchTab();

  @override
  State<_TorchTab> createState() => _TorchTabState();
}

class _TorchTabState extends State<_TorchTab> {
  bool? _available;
  bool _isOn = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkTorch();
  }

  @override
  void dispose() {
    if (_isOn) {
      TorchLight.disableTorch().catchError((_) {});
    }
    super.dispose();
  }

  Future<void> _checkTorch() async {
    try {
      final ok = await TorchLight.isTorchAvailable();
      if (!mounted) return;
      setState(() => _available = ok);
    } catch (_) {
      if (!mounted) return;
      setState(() => _available = false);
    }
  }

  Future<void> _toggle() async {
    setState(() => _error = null);
    try {
      if (_isOn) {
        await TorchLight.disableTorch();
      } else {
        await TorchLight.enableTorch();
      }
      if (!mounted) return;
      setState(() => _isOn = !_isOn);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'No se pudo cambiar la linterna: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_available == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_available == false) {
      return const EmptyStateView(
        icon: Icons.flash_off_outlined,
        title: 'Flash no disponible',
        description:
            'Este dispositivo no dispone de flash LED compatible para usar como linterna.',
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              _isOn ? Icons.flashlight_on : Icons.flashlight_off,
              size: 84,
              color: _isOn
                  ? const Color(0xFFD49200)
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 220,
              height: 54,
              child: FilledButton(
                onPressed: _toggle,
                child: Text(
                  _isOn ? 'Apagar linterna' : 'Encender linterna',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// --- 4. CONVERSOR ---

class _ConverterTab extends StatefulWidget {
  const _ConverterTab();

  @override
  State<_ConverterTab> createState() => _ConverterTabState();
}

class _ConverterTabState extends State<_ConverterTab> {
  ConverterCategory _category = ConverterCategory.distance;
  final TextEditingController _inputCtrl = TextEditingController(text: '1');
  late String _fromUnit;
  late String _toUnit;

  @override
  void initState() {
    super.initState();
    final units = UnitConverter.unitsFor(_category);
    _fromUnit = units[1]; // km
    _toUnit = units[0]; // m
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  void _selectCategory(ConverterCategory cat) {
    final units = UnitConverter.unitsFor(cat);
    setState(() {
      _category = cat;
      _fromUnit = units.first;
      _toUnit = units.length > 1 ? units[1] : units.first;
    });
  }

  @override
  Widget build(BuildContext context) {
    final units = UnitConverter.unitsFor(_category);
    final raw = double.tryParse(_inputCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    final converted = UnitConverter.convert(
      category: _category,
      value: raw,
      from: _fromUnit,
      to: _toUnit,
    );

    return ListView(
      padding: const EdgeInsets.all(14),
      children: <Widget>[
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: ConverterCategory.values
              .map(
                (cat) => ChoiceChip(
                  label: Text(cat.label),
                  selected: _category == cat,
                  onSelected: (_) => _selectCategory(cat),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _inputCtrl,
          keyboardType:
              const TextInputType.numberWithOptions(signed: true, decimal: true),
          decoration: const InputDecoration(labelText: 'Valor'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _fromUnit,
                decoration: const InputDecoration(labelText: 'De'),
                items: units
                    .map((u) => DropdownMenuItem<String>(value: u, child: Text(u)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _fromUnit = v);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _toUnit,
                decoration: const InputDecoration(labelText: 'A'),
                items: units
                    .map((u) => DropdownMenuItem<String>(value: u, child: Text(u)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _toUnit = v);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: <Widget>[
                Text(
                  'Resultado',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  '${converted.toStringAsFixed(converted.abs() < 10 ? 3 : 2)} $_toUnit',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// --- 5. NOTAS LOCALES ---

class _NotesTab extends StatefulWidget {
  const _NotesTab();

  @override
  State<_NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends State<_NotesTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _favoritesOnly = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _editNoteDialog([NoteItem? existing]) async {
    final appState = AppStateScope.of(context);
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final bodyCtrl = TextEditingController(text: existing?.body ?? '');
    final catCtrl = TextEditingController(text: existing?.category ?? 'General');

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existing == null ? 'Nueva nota' : 'Editar nota'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Título'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: catCtrl,
                decoration: const InputDecoration(labelText: 'Categoría'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: bodyCtrl,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Contenido'),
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
      final title = titleCtrl.text.trim();
      final body = bodyCtrl.text.trim();
      final category =
          catCtrl.text.trim().isEmpty ? 'General' : catCtrl.text.trim();
      if (title.isNotEmpty) {
        if (existing == null) {
          appState.createNote(title: title, body: body, category: category);
        } else {
          appState.updateNote(
            id: existing.id,
            title: title,
            body: body,
            category: category,
          );
        }
      }
    }

    titleCtrl.dispose();
    bodyCtrl.dispose();
    catCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final notes = appState.listNotes(
      query: _searchCtrl.text,
      favoritesOnly: _favoritesOnly,
    );

    return Scaffold(
      floatingActionButton: FloatingActionButton.small(
        heroTag: 'add_note',
        tooltip: 'Nueva nota',
        onPressed: () => _editNoteDialog(),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Buscar notas…',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('Favoritas'),
                  selected: _favoritesOnly,
                  onSelected: (v) => setState(() => _favoritesOnly = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: notes.isEmpty
                ? const EmptyStateView(
                    icon: Icons.note_alt_outlined,
                    title: 'Sin notas locales',
                    description:
                        'Apunta teléfonos, puntos de encuentro o listas rápidas. '
                        'Las notas también se indexan en el buscador global FTS5.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 72),
                    itemCount: notes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final note = notes[index];
                      return Card(
                        child: ListTile(
                          title: Text(
                            note.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${note.category}${note.body.isNotEmpty ? '\n${note.body}' : ''}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              IconButton(
                                icon: Icon(
                                  note.isFavorite
                                      ? Icons.star
                                      : Icons.star_border,
                                ),
                                onPressed: () =>
                                    appState.toggleNoteFavorite(note),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => appState.deleteNote(note.id),
                              ),
                            ],
                          ),
                          onTap: () => _editNoteDialog(note),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
