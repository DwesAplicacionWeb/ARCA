import 'dart:convert';

/// Construye un estilo MapLibre JSON 100 % offline para archivos locales `.pmtiles`.
///
/// No referencia fuentes, sprites ni servidores remotos para garantizar
/// renderizado completo en modo avión.
abstract final class PmTilesStyleBuilder {
  /// Convierte una ruta local absoluta al esquema `pmtiles://file:///...`.
  static String toPmTilesUrl(String localFilePath) {
    final normalized = localFilePath.replaceAll('\\', '/');
    final withLeadingSlash =
        normalized.startsWith('/') ? normalized : '/$normalized';
    return 'pmtiles://file://$withLeadingSlash';
  }

  /// Estilo vectorial ligero compatible con esquemas OpenMapTiles / Protomaps.
  static String buildOfflineStyleJson(String localPmTilesPath) {
    final url = toPmTilesUrl(localPmTilesPath);
    final style = <String, Object?>{
      'version': 8,
      'name': 'Refugio Offline Vector',
      'sources': <String, Object?>{
        'offline_pmtiles': <String, Object?>{
          'type': 'vector',
          'url': url,
        },
      },
      'layers': <Map<String, Object?>>[
        <String, Object?>{
          'id': 'background',
          'type': 'background',
          'paint': <String, Object?>{
            'background-color': '#EEF1E8',
          },
        },
        <String, Object?>{
          'id': 'water_omt',
          'type': 'fill',
          'source': 'offline_pmtiles',
          'source-layer': 'water',
          'paint': <String, Object?>{
            'fill-color': '#A9CCE3',
          },
        },
        <String, Object?>{
          'id': 'landcover_omt',
          'type': 'fill',
          'source': 'offline_pmtiles',
          'source-layer': 'landcover',
          'paint': <String, Object?>{
            'fill-color': '#D7E5CB',
            'fill-opacity': 0.55,
          },
        },
        <String, Object?>{
          'id': 'park_omt',
          'type': 'fill',
          'source': 'offline_pmtiles',
          'source-layer': 'park',
          'paint': <String, Object?>{
            'fill-color': '#C4DFB6',
            'fill-opacity': 0.6,
          },
        },
        <String, Object?>{
          'id': 'landuse_omt',
          'type': 'fill',
          'source': 'offline_pmtiles',
          'source-layer': 'landuse',
          'paint': <String, Object?>{
            'fill-color': '#DFE2DA',
            'fill-opacity': 0.45,
          },
        },
        <String, Object?>{
          'id': 'roads_minor_omt',
          'type': 'line',
          'source': 'offline_pmtiles',
          'source-layer': 'transportation',
          'filter': <Object?>[
            'in',
            'class',
            'minor',
            'service',
            'track',
            'path',
            'tertiary',
          ],
          'paint': <String, Object?>{
            'line-color': '#8C968F',
            'line-width': 1.2,
          },
        },
        <String, Object?>{
          'id': 'roads_major_omt',
          'type': 'line',
          'source': 'offline_pmtiles',
          'source-layer': 'transportation',
          'filter': <Object?>[
            'in',
            'class',
            'motorway',
            'trunk',
            'primary',
            'secondary',
          ],
          'paint': <String, Object?>{
            'line-color': '#D97B29',
            'line-width': 2.2,
          },
        },
        <String, Object?>{
          'id': 'roads_pmtiles',
          'type': 'line',
          'source': 'offline_pmtiles',
          'source-layer': 'roads',
          'paint': <String, Object?>{
            'line-color': '#C97A34',
            'line-width': 1.6,
          },
        },
        <String, Object?>{
          'id': 'buildings_omt',
          'type': 'fill',
          'source': 'offline_pmtiles',
          'source-layer': 'building',
          'paint': <String, Object?>{
            'fill-color': '#CFCBC2',
            'fill-opacity': 0.7,
          },
        },
        <String, Object?>{
          'id': 'boundaries_omt',
          'type': 'line',
          'source': 'offline_pmtiles',
          'source-layer': 'boundary',
          'paint': <String, Object?>{
            'line-color': '#5C645E',
            'line-width': 1.0,
            'line-dasharray': <double>[3, 2],
          },
        },
      ],
    };
    return jsonEncode(style);
  }
}
