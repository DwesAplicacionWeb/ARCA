import 'package:material_ui/material_ui.dart';

/// Aviso visible para identificar claramente fichas estructurales demostrativas.
class DemoContentBanner extends StatelessWidget {
  const DemoContentBanner({
    super.key,
    this.message =
        'Contenido demostrativo: esta sección muestra la estructura funcional '
        'sin recomendaciones médicas ni de supervivencia reales. En la Fase 2 se '
        'sustituirá por guías oficiales con licencia documentada.',
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark
        ? const Color(0xFF332611)
        : const Color(0xFFFFF4DE);
    final borderColor = isDark
        ? const Color(0xFF8C6218)
        : const Color(0xFFE0B25A);
    final fgColor = isDark
        ? const Color(0xFFFFDF9E)
        : const Color(0xFF5C3B00);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline, color: fgColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: fgColor,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
