import 'package:go_router/go_router.dart';

import '../features/emergency/emergency_screen.dart';
import '../features/encyclopedia/encyclopedia_screen.dart';
import '../features/encyclopedia/kiwix_catalog_screen.dart';
import '../features/home/home_screen.dart';
import '../features/library/document_viewer_screen.dart';
import '../features/library/library_screen.dart';
import '../features/maps/maps_screen.dart';
import '../features/medical/medical_screen.dart';
import '../features/packages/packages_screen.dart';
import '../features/prepper/pantry_screen.dart';
import '../features/search/global_search_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/settings/storage_screen.dart';
import '../features/survival/survival_screen.dart';
import '../features/tools/tools_screen.dart';

/// Configuración central de rutas declarativas con `go_router`.
GoRouter createAppRouter() {
  return GoRouter(
    initialLocation: '/',
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/buscar',
        builder: (context, state) {
          final query = state.uri.queryParameters['q'] ?? '';
          return GlobalSearchScreen(initialQuery: query);
        },
      ),
      GoRoute(
        path: '/biblioteca',
        builder: (context, state) => const LibraryScreen(),
      ),
      GoRoute(
        path: '/documento/:id',
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
          final page =
              int.tryParse(state.uri.queryParameters['page'] ?? '') ?? 1;
          final highlight = state.uri.queryParameters['q'] ?? '';
          return DocumentViewerScreen(
            documentId: id,
            initialPageOrSection: page < 1 ? 1 : page,
            highlightQuery: highlight,
          );
        },
      ),
      GoRoute(
        path: '/enciclopedia',
        builder: (context, state) => const EncyclopediaScreen(),
      ),
      GoRoute(
        path: '/enciclopedia/catalogo',
        builder: (context, state) => const KiwixCatalogScreen(),
      ),
      GoRoute(
        path: '/mapas',
        builder: (context, state) => const MapsScreen(),
      ),
      GoRoute(
        path: '/supervivencia',
        builder: (context, state) => const SurvivalScreen(),
      ),
      GoRoute(
        path: '/medicina',
        builder: (context, state) => const MedicalScreen(),
      ),
      GoRoute(
        path: '/herramientas',
        builder: (context, state) => const ToolsScreen(),
      ),
      GoRoute(
        path: '/despensa',
        builder: (context, state) => const PantryScreen(),
      ),
      GoRoute(
        path: '/emergencia',
        builder: (context, state) => const EmergencyScreen(),
      ),
      GoRoute(
        path: '/ajustes',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/paquetes',
        builder: (context, state) => const PackagesScreen(),
      ),
      GoRoute(
        path: '/almacenamiento',
        builder: (context, state) => const StorageScreen(),
      ),
    ],
  );
}
