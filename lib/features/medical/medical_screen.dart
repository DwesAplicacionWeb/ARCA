import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/database/medical_cards_seed.dart';
import '../../core/models/document_item.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/empty_state_view.dart';

/// Sección de medicina y primeros auxilios: tarjetas tácticas rápidas y manuales importados.
class MedicalScreen extends StatefulWidget {
  const MedicalScreen({super.key});

  @override
  State<MedicalScreen> createState() => _MedicalScreenState();
}

class _MedicalScreenState extends State<MedicalScreen> {
  MedicalCardPriority? _selectedPriority;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appState = AppStateScope.of(context);

    final medicalCards = appState.listDocuments(sourceType: 'medical_card');
    final userMedicalDocs = appState.listDocuments(
      category: DocumentCategories.firstAid,
      sourceType: 'user',
    );

    final filteredCards = medicalCards.where((doc) {
      if (_selectedPriority == null) return true;
      final card = findMedicalCardByFilePath(doc.filePath);
      return card?.priority == _selectedPriority;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medicina y primeros auxilios'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Buscar',
            icon: const Icon(Icons.search),
            onPressed: () => context.push('/buscar'),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text('Todas (${medicalCards.length})'),
                    selected: _selectedPriority == null,
                    onSelected: (_) => setState(() => _selectedPriority = null),
                  ),
                ),
                ...MedicalCardPriority.values.map(
                  (priority) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(priority.label),
                      selected: _selectedPriority == priority,
                      onSelected: (selected) => setState(
                        () => _selectedPriority = selected ? priority : null,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: filteredCards.isEmpty && userMedicalDocs.isEmpty
                ? const EmptyStateView(
                    icon: Icons.medical_services_outlined,
                    title: 'Sin fichas en este filtro',
                    description:
                        'Cambia el filtro de prioridad o importa manuales en '
                        'PDF, EPUB o TXT desde la Biblioteca.',
                  )
                : ListView(
                    padding: const EdgeInsets.all(12),
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        child: Text(
                          'Tarjetas de consulta rápida en campo (uso personal offline). '
                          'No sustituyen atención médica profesional cuando exista asistencia disponible.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...filteredCards.map(
                        (doc) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _MedicalCardTile(
                            document: doc,
                            card: findMedicalCardByFilePath(doc.filePath),
                            onTap: () => context.push('/documento/${doc.id}'),
                          ),
                        ),
                      ),
                      if (userMedicalDocs.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 10),
                        Text(
                          'MANUALES IMPORTADOS EN BIBLIOTECA',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: AppTheme.signalAmber,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...userMedicalDocs.map(
                          (doc) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Card(
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                leading: const Icon(Icons.menu_book_outlined),
                                title: Text(
                                  doc.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '${doc.format.label} · ${doc.pageCount} pág.',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () =>
                                    context.push('/documento/${doc.id}'),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _MedicalCardTile extends StatelessWidget {
  const _MedicalCardTile({
    required this.document,
    required this.card,
    required this.onTap,
  });

  final DocumentItem document;
  final MedicalQuickCard? card;
  final VoidCallback onTap;

  Color _priorityColor(MedicalCardPriority priority) {
    return switch (priority) {
      MedicalCardPriority.critical => AppTheme.emergencyRed,
      MedicalCardPriority.urgent => AppTheme.signalAmber,
      MedicalCardPriority.environmental => const Color(0xFF4A90A4),
      MedicalCardPriority.protocol => AppTheme.forestGreen,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final priority = card?.priority ?? MedicalCardPriority.protocol;
    final accent = _priorityColor(priority);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: accent.withValues(alpha: 0.6)),
                    ),
                    child: Text(
                      priority.label,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: accent,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (document.isFavorite)
                    const Icon(
                      Icons.star,
                      size: 18,
                      color: AppTheme.signalAmber,
                    ),
                  const Icon(Icons.chevron_right, size: 20),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                document.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (card != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  card!.summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
