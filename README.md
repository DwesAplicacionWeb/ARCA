# ARCA

Aplicación Android de conocimiento, cartografía y supervivencia **sin conexión a Internet**, orientada inicialmente a España y optimizada para dispositivos Android antiguos (Android 7.0+ / API 24, 2 GB de RAM).

## Principios

- Sin inteligencia artificial.
- Sin Firebase, analítica, telemetría ni publicidad.
- Sin cuentas de usuario ni servicios en la nube para consultas.
- Todas las consultas funcionan completamente sin conexión una vez instalados los contenidos.
- Licencia: **GNU General Public License v3.0 (GPL-3.0)** (ver [LICENSE](LICENSE)).

## Estado actual: Fase 1 (Base funcional)

Implementado en esta fase:

- Proyecto Flutter modular (`lib/app`, `lib/core`, `lib/features`, `lib/shared`) con `minSdk = 24`.
- Interfaz Material 3 sobria en español, modo claro/oscuro, pensada para pantallas pequeñas (`320x568`) y sin animaciones pesadas.
- Base de datos local **SQLite + FTS5** (`sqlite3` + `sqlite3_flutter_libs`) con tokenizador `unicode61 remove_diacritics 2` (insensible a mayúsculas y tolerante a tildes).
- Estructura de guías esenciales demostrativas (marcadas claramente como `[CONTENIDO DEMOSTRATIVO]`) para las 7 áreas previstas.
- Biblioteca personal con importación de documentos **PDF**, **EPUB** y **TXT** mediante Storage Access Framework (`file_picker`), cálculo de hash SHA-256 en streaming para evitar duplicados, favoritos, colecciones, renombrado y eliminación.
- Indexación incremental con detección de PDF escaneados sin capa de texto (`needs_ocr`).
- Buscador global offline federable (arquitectura lista para integrar `libkiwix` / ZIM en Fase 3 con pesos anti-monopolio), búsqueda de palabras y frases exactas, filtros por categoría, fragmentos resaltados (`snippet`), historial y apertura directa en la página o sección correspondiente.
- Pantallas de Enciclopedia, Mapas y Herramientas preparadas como marcadores de fase (Fases 3, 4 y 5), y pantalla de Emergencia independiente con acceso al marcador `112`.

## Planificación futura

- **Fase 2**: Gestor de descargas HTTPS reanudables, manifiestos verificables (`catalog.json`), SHA-256, importación de paquetes desde almacenamiento externo y gestión de almacenamiento.
- **Fase 3**: Enciclopedia offline con `org.kiwix:libkiwix` (GPL-3.0) y archivos `.zim` filtrados en español integrados en el buscador global.
- **Fase 4**: Mapas offline con MapLibre + `.pmtiles` por CCAA/provincia (OpenStreetMap e IGN/CNIG), GPS offline y rutas GPX.
- **Fase 5**: Herramientas offline (brújula, GPS, linterna, conversor, notas), **Despensa y preparación (Prepper)** (inventario doméstico en SQLite, control de caducidades FEFO, ubicaciones, stock mínimo, cálculo orientativo de autonomía, listas de verificación 72 h/apagón e integración FTS5) y mejoras de Modo Emergencia.
- **Fase 6**: Optimización para 2 GB de RAM, pruebas en dispositivo real sin conexión y APK release.

## Requisitos de desarrollo

- Flutter 3.x+ (probado con Flutter 3.50.3 / Dart 3.14.3)
- Android SDK (API 24+)

## Comandos principales

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```
