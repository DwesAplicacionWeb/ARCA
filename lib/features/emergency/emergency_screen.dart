import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/database/medical_cards_seed.dart';
import '../../shared/theme/app_theme.dart';

/// Acceso rápido independiente para situaciones de emergencia.
class EmergencyScreen extends StatelessWidget {
  const EmergencyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appState = AppStateScope.of(context);
    final essentialGuides = appState.listDocuments(sourceType: 'essential');
    final criticalCards = appState
        .listDocuments(sourceType: 'medical_card')
        .where(
          (doc) =>
              findMedicalCardByFilePath(doc.filePath)?.priority ==
              MedicalCardPriority.critical,
        )
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('MODO EMERGENCIA'),
        backgroundColor: AppTheme.emergencyRed,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          if (criticalCards.isNotEmpty) ...<Widget>[
            Text(
              'TARJETAS CRÍTICAS (ACCESO INMEDIATO)',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: AppTheme.emergencyRed,
              ),
            ),
            const SizedBox(height: 8),
            ...criticalCards.map((doc) {
              final card = findMedicalCardByFilePath(doc.filePath);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(
                      color: AppTheme.emergencyRed.withValues(alpha: 0.55),
                    ),
                  ),
                  child: ListTile(
                    leading: const Icon(
                      Icons.medical_services_outlined,
                      color: AppTheme.emergencyRed,
                    ),
                    title: Text(
                      doc.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: card != null
                        ? Text(
                            card.summary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          )
                        : null,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/documento/${doc.id}'),
                  ),
                ),
              );
            }),
            const SizedBox(height: 12),
          ],
          Text(
            'GUÍAS ESENCIALES LOCALES',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
              color: AppTheme.signalAmber,
            ),
          ),
          const SizedBox(height: 8),
          ...essentialGuides.map(
            (doc) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: Text(
                    doc.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(doc.category),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/documento/${doc.id}'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
