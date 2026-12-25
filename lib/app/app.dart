import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/theme/app_theme.dart';
import 'app_state.dart';
import 'router.dart';

/// Widget raíz de Refugio Offline.
class RefugioOfflineApp extends StatefulWidget {
  const RefugioOfflineApp({
    super.key,
    required this.appState,
  });

  final AppState appState;

  @override
  State<RefugioOfflineApp> createState() => _RefugioOfflineAppState();
}

class _RefugioOfflineAppState extends State<RefugioOfflineApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = createAppRouter();
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppStateScope(
      appState: widget.appState,
      child: AnimatedBuilder(
        animation: widget.appState,
        builder: (context, _) {
          return MaterialApp.router(
            title: 'ARCA',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: widget.appState.themeMode,
            routerConfig: _router,
          );
        },
      ),
    );
  }
}
