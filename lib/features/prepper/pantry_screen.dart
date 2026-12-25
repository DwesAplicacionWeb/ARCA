import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/models/tools_models.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/empty_state_view.dart';

/// Módulo Despensa y preparación (Prepper): inventario FEFO, autonomía y checklists.
class PantryScreen extends StatefulWidget {
  const PantryScreen({super.key});

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  int _tabIndex = 0; // 0: Inventario, 1: Checklists
  String? _selectedCategory;
  String _selectedChecklist = PrepListNames.kit72h;

  Future<void> _addItemDialog() async {
    final appState = AppStateScope.of(context);
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final unitCtrl = TextEditingController(text: 'ud');
    final minCtrl = TextEditingController(text: '0');
    final noteCtrl = TextEditingController();
    var category = PantryCategories.food;
    var location = PantryLocations.all.first;
    DateTime? expirationDate;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Añadir artículo'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nombre',
                    hintText: 'Ej.: Garrafas de agua, pilas AA…',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Categoría'),
                  items: PantryCategories.all
                      .map((c) => DropdownMenuItem<String>(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => category = v);
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Cantidad'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: unitCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Unidad',
                          hintText: 'L, kg, ud',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: minCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Stock mín.'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: location,
                        decoration: const InputDecoration(labelText: 'Ubicación'),
                        items: PantryLocations.all
                            .map((l) =>
                                DropdownMenuItem<String>(value: l, child: Text(l)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setDialogState(() => location = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: expirationDate ?? now.add(const Duration(days: 180)),
                      firstDate: now.subtract(const Duration(days: 365)),
                      lastDate: now.add(const Duration(days: 3650)),
                    );
                    if (picked != null) {
                      setDialogState(() => expirationDate = picked);
                    }
                  },
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(
                    expirationDate == null
                        ? 'Añadir fecha de caducidad'
                        : 'Caduca: ${expirationDate!.day}/${expirationDate!.month}/${expirationDate!.year}',
                  ),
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
      ),
    );

    if (saved ?? false) {
      final name = nameCtrl.text.trim();
      final qty = double.tryParse(qtyCtrl.text.trim().replaceAll(',', '.')) ?? 0;
      final minQty =
          double.tryParse(minCtrl.text.trim().replaceAll(',', '.')) ?? 0;
      if (name.isNotEmpty) {
        appState.addPantryItem(
          name: name,
          category: category,
          quantity: qty,
          unit: unitCtrl.text.trim(),
          minStock: minQty,
          location: location,
          expirationDate: expirationDate,
          note: noteCtrl.text.trim(),
        );
      }
    }

    nameCtrl.dispose();
    qtyCtrl.dispose();
    unitCtrl.dispose();
    minCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _addChecklistItemDialog() async {
    final appState = AppStateScope.of(context);
    final ctrl = TextEditingController();
    final label = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Añadir a $_selectedChecklist'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Elemento'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctrl.text.trim()),
            child: const Text('Añadir'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (label != null && label.isNotEmpty) {
      appState.addPrepChecklistItem(_selectedChecklist, label);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Despensa y preparación'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _tabIndex == 0 ? _addItemDialog : _addChecklistItemDialog,
        icon: const Icon(Icons.add),
        label: Text(_tabIndex == 0 ? 'Artículo' : 'Elemento'),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  ChoiceChip(
                    label: const Text('Inventario FEFO'),
                    selected: _tabIndex == 0,
                    onSelected: (_) => setState(() => _tabIndex = 0),
                  ),
                  ChoiceChip(
                    label: const Text('Checklists'),
                    selected: _tabIndex == 1,
                    onSelected: (_) => setState(() => _tabIndex = 1),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _tabIndex == 0
                ? _buildInventory(appState)
                : _buildChecklists(appState),
          ),
        ],
      ),
    );
  }

  Widget _buildInventory(AppState appState) {
    final theme = Theme.of(context);
    final allItems = appState.listPantryItems();
    final filtered = appState.listPantryItems(category: _selectedCategory);
    final persons = appState.householdPersons;

    // Cálculo orientativo de autonomía de agua (referencia: 2 L / persona / día).
    final waterLiters = allItems
        .where(
          (i) =>
              i.category == PantryCategories.water &&
              i.unit.toLowerCase() == 'l',
        )
        .fold<double>(0.0, (sum, i) => sum + i.quantity);
    final waterDays = persons > 0 ? waterLiters / (persons * 2.0) : 0.0;
    final alertCount = allItems
        .where(
          (i) =>
              i.isLowStock ||
              i.getExpirationStatus() == ExpirationStatus.expired ||
              i.getExpirationStatus() == ExpirationStatus.expiringSoon,
        )
        .length;

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Agua registrada: ${waterLiters.toStringAsFixed(1)} L',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Autonomía orientativa: ${waterDays.toStringAsFixed(1)} días ($persons pers. × 2 L/día)',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (alertCount > 0)
                    Text(
                      '$alertCount alertas de stock o caducidad',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppTheme.emergencyRed,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'Personas:',
                        style: theme.textTheme.bodySmall,
                      ),
                      IconButton(
                        tooltip: 'Menos personas',
                        onPressed: persons > 1
                            ? () => appState.setHouseholdPersons(persons - 1)
                            : null,
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text(
                        '$persons',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      IconButton(
                        tooltip: 'Más personas',
                        onPressed: () =>
                            appState.setHouseholdPersons(persons + 1),
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
                ],
              ),
            ),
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
                  label: const Text('Todo'),
                  selected: _selectedCategory == null,
                  onSelected: (_) => setState(() => _selectedCategory = null),
                ),
              ),
              ...PantryCategories.all.map(
                (cat) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(cat),
                    selected: _selectedCategory == cat,
                    onSelected: (v) =>
                        setState(() => _selectedCategory = v ? cat : null),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? EmptyStateView(
                  icon: Icons.inventory_outlined,
                  title: 'Despensa vacía',
                  description:
                      'Registra agua, conservas, pilas y botiquín para controlar '
                      'caducidades (FEFO) y stock mínimo sin conexión.',
                  actionLabel: 'Añadir artículo',
                  onAction: _addItemDialog,
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    final expStatus = item.getExpirationStatus();
                    final expText = item.expirationDate == null
                        ? ''
                        : ' · Cad: ${item.expirationDate!.day}/${item.expirationDate!.month}/${item.expirationDate!.year}';

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              item.name,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${item.location} · ${item.category}$expText',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            if (expStatus == ExpirationStatus.expired ||
                                expStatus == ExpirationStatus.expiringSoon ||
                                item.isLowStock) ...<Widget>[
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: <Widget>[
                                  if (expStatus == ExpirationStatus.expired)
                                    const _AlertBadge(
                                      'Caducado',
                                      AppTheme.emergencyRed,
                                    ),
                                  if (expStatus ==
                                      ExpirationStatus.expiringSoon)
                                    const _AlertBadge(
                                      'Caduca pronto',
                                      AppTheme.warningAmber,
                                    ),
                                  if (item.isLowStock)
                                    const _AlertBadge(
                                      'Stock bajo',
                                      AppTheme.warningAmber,
                                    ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 6),
                            Row(
                              children: <Widget>[
                                IconButton(
                                  tooltip: 'Restar 1',
                                  icon: const Icon(Icons.remove),
                                  onPressed: () =>
                                      appState.adjustPantryQuantity(item, -1),
                                ),
                                Text(
                                  '${item.quantity == item.quantity.roundToDouble() ? item.quantity.toInt() : item.quantity.toStringAsFixed(1)} ${item.unit}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Sumar 1',
                                  icon: const Icon(Icons.add),
                                  onPressed: () =>
                                      appState.adjustPantryQuantity(item, 1),
                                ),
                                const Spacer(),
                                IconButton(
                                  tooltip: 'Eliminar',
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 20,
                                  ),
                                  onPressed: () =>
                                      appState.deletePantryItem(item.id),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildChecklists(AppState appState) {
    final items = appState.listPrepChecklist(_selectedChecklist);
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(10),
          child: Wrap(
            spacing: 8,
            children: PrepListNames.all
                .map(
                  (name) => ChoiceChip(
                    label: Text(name),
                    selected: _selectedChecklist == name,
                    onSelected: (_) => setState(() => _selectedChecklist = name),
                  ),
                )
                .toList(),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 88),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return CheckboxListTile(
                value: item.checked,
                title: Text(item.label),
                onChanged: (_) => appState.togglePrepChecklistItem(item),
                secondary: IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () => appState.deletePrepChecklistItem(item.id),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _AlertBadge extends StatelessWidget {
  const _AlertBadge(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
