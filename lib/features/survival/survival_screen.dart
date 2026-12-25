import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/models/document_item.dart';
import '../../shared/widgets/empty_state_view.dart';

/// Listado de guías esenciales de supervivencia, agua, refugio y protección civil.
class SurvivalScreen extends StatelessWidget {
  const SurvivalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final docs = appState.listDocuments(
      categories: DocumentCategories.survivalGroup,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Supervivencia'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Buscar',
            icon: const Icon(Icons.search),
            onPressed: () => context.push('/buscar'),
          ),
        ],
      ),
      body: docs.isEmpty
          ? const EmptyStateView(
              icon: Icons.forest_outlined,
              title: 'Sin guías registradas',
              description:
                  'Importa manuales de supervivencia desde la Biblioteca.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: docs.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final doc = docs[index];
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: const Icon(Icons.menu_book_outlined),
                    title: Text(
                      doc.title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${doc.category} · ${doc.pageCount} secciones',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/documento/${doc.id}'),
                  ),
                );
              },
            ),
    );
  }
}
