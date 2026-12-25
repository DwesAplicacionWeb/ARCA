import 'package:material_ui/material_ui.dart';

/// Transición instantánea para reducir carga gráfica en dispositivos antiguos.
class InstantPageTransitionsBuilder extends PageTransitionsBuilder {
  const InstantPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}

/// Paleta táctica inspirada en el logotipo de ARCA (oliva militar, carbón y ámbar).
abstract final class AppTheme {
  static const Color forestGreen = Color(0xFF819147); // Oliva ARCA
  static const Color slateEarth = Color(0xFF5A6352);
  static const Color signalAmber = Color(0xFFC87930); // Ámbar ventana ARCA
  static const Color emergencyRed = Color(0xFFBA3A2E);
  static const Color warningAmber = Color(0xFFC87930);

  // Tonos oscuros tácticos (bajo consumo en pantallas OLED y alta legibilidad).
  static const Color _tacticalBg = Color(0xFF111310);
  static const Color _tacticalSurface = Color(0xFF1A1D18);
  static const Color _tacticalSurfaceHigh = Color(0xFF232720);
  static const Color _tacticalBorder = Color(0xFF33392E);
  static const Color _tacticalText = Color(0xFFE7EAE2);
  static const Color _tacticalMuted = Color(0xFF9EA695);

  static const PageTransitionsTheme _instantTransitions = PageTransitionsTheme(
    builders: <TargetPlatform, PageTransitionsBuilder>{
      TargetPlatform.android: InstantPageTransitionsBuilder(),
      TargetPlatform.iOS: InstantPageTransitionsBuilder(),
      TargetPlatform.linux: InstantPageTransitionsBuilder(),
      TargetPlatform.windows: InstantPageTransitionsBuilder(),
      TargetPlatform.macOS: InstantPageTransitionsBuilder(),
    },
  );

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: forestGreen,
      brightness: Brightness.light,
      primary: const Color(0xFF55622B),
      secondary: slateEarth,
      tertiary: signalAmber,
      error: emergencyRed,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      pageTransitionsTheme: _instantTransitions,
      scaffoldBackgroundColor: const Color(0xFFEDEFE8),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF20241D),
        foregroundColor: _tacticalText,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: const Color(0xFFF8F9F5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: Color(0xFFCBD1C2), width: 1.1),
        ),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: Color(0xFF6B7461)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: Color(0xFFBCC3B2)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: Color(0xFFBCC3B2)),
        ),
      ),
    );
  }

  static ThemeData dark() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: forestGreen,
      onPrimary: Color(0xFF14180B),
      primaryContainer: Color(0xFF2B321A),
      onPrimaryContainer: Color(0xFFDCE7AF),
      secondary: slateEarth,
      onSecondary: _tacticalText,
      secondaryContainer: _tacticalSurfaceHigh,
      onSecondaryContainer: _tacticalText,
      tertiary: signalAmber,
      onTertiary: Color(0xFF1D1105),
      tertiaryContainer: Color(0xFF3E2610),
      onTertiaryContainer: Color(0xFFFFD8B0),
      error: emergencyRed,
      onError: Colors.white,
      errorContainer: Color(0xFF471915),
      onErrorContainer: Color(0xFFFFCFC9),
      surface: _tacticalSurface,
      onSurface: _tacticalText,
      onSurfaceVariant: _tacticalMuted,
      surfaceContainerHighest: _tacticalSurfaceHigh,
      outline: Color(0xFF464E3F),
      outlineVariant: _tacticalBorder,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      pageTransitionsTheme: _instantTransitions,
      scaffoldBackgroundColor: _tacticalBg,
      dividerColor: _tacticalBorder,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF161914),
        foregroundColor: _tacticalText,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        shape: Border(
          bottom: BorderSide(color: _tacticalBorder, width: 1),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: _tacticalSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: _tacticalBorder, width: 1.1),
        ),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: Color(0xFF4A5342)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: _tacticalSurfaceHigh,
        selectedColor: const Color(0xFF333D1F),
        side: const BorderSide(color: _tacticalBorder),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
        ),
        labelStyle: const TextStyle(color: _tacticalText, fontSize: 12),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF151813),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: _tacticalBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: _tacticalBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: forestGreen, width: 1.4),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: _tacticalSurfaceHigh,
        contentTextStyle: TextStyle(color: _tacticalText),
      ),
    );
  }
}
