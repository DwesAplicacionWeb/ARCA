# Catálogo estático (`catalog.json`) para Refugio Offline

Esta carpeta contiene una **plantilla** para publicar tus propios paquetes (mapas `.pmtiles` por CCAA/provincia, manuales PDF/EPUB de licencia abierta o archivos `.zim`) sin servidor propio ni Firebase.

## Cómo usarla

1. Copia `catalog.example.json` como `catalog.json`.
2. Genera el tamaño exacto en bytes y el hash SHA-256 de cada archivo:
   ```powershell
   .\catalog\generate_sha256.ps1 -FilePath "C:\ruta\navarra.pmtiles"
   ```
3. Sube los archivos y el `catalog.json` a un alojamiento estático HTTPS (por ejemplo, **GitHub Releases** o **GitHub Pages**).
4. En **Refugio Offline → Paquetes y descargas → Catálogo HTTPS**, pega la URL HTTPS de tu `catalog.json`.

> **Importante:** Refugio Offline solo acepta URLs `https://` y hashes SHA-256 de 64 caracteres hexadecimales válidos. Si quieres descargar **Wikipedia filtrada en español**, también puedes usar directamente el botón **«Descargar de Kiwix»** dentro de la pantalla **Enciclopedia**.
