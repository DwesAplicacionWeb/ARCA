/// Metadatos de referencia de comunidades autónomas de España para mapas offline.
class SpainRegionDef {
  const SpainRegionDef({
    required this.id,
    required this.name,
    required this.centerLat,
    required this.centerLng,
    required this.defaultZoom,
    this.priority = false,
  });

  final String id;
  final String name;
  final double centerLat;
  final double centerLng;
  final double defaultZoom;
  final bool priority;
}

/// Regiones iniciales prioritarias (Navarra, País Vasco, La Rioja, Aragón)
/// seguidas del resto de España. La app no incluye mapas pesados de serie.
const List<SpainRegionDef> kSpainRegions = <SpainRegionDef>[
  SpainRegionDef(
    id: 'navarra',
    name: 'Navarra',
    centerLat: 42.6954,
    centerLng: -1.6761,
    defaultZoom: 8.6,
    priority: true,
  ),
  SpainRegionDef(
    id: 'pais-vasco',
    name: 'País Vasco',
    centerLat: 43.0050,
    centerLng: -2.6167,
    defaultZoom: 8.7,
    priority: true,
  ),
  SpainRegionDef(
    id: 'la-rioja',
    name: 'La Rioja',
    centerLat: 42.2871,
    centerLng: -2.5396,
    defaultZoom: 9.0,
    priority: true,
  ),
  SpainRegionDef(
    id: 'aragon',
    name: 'Aragón',
    centerLat: 41.5976,
    centerLng: -0.9057,
    defaultZoom: 7.4,
    priority: true,
  ),
  SpainRegionDef(
    id: 'andalucia',
    name: 'Andalucía',
    centerLat: 37.5443,
    centerLng: -4.7278,
    defaultZoom: 6.8,
  ),
  SpainRegionDef(
    id: 'asturias',
    name: 'Asturias',
    centerLat: 43.3614,
    centerLng: -5.8593,
    defaultZoom: 8.4,
  ),
  SpainRegionDef(
    id: 'baleares',
    name: 'Illes Balears',
    centerLat: 39.6953,
    centerLng: 3.0176,
    defaultZoom: 8.2,
  ),
  SpainRegionDef(
    id: 'canarias',
    name: 'Canarias',
    centerLat: 28.2916,
    centerLng: -16.6291,
    defaultZoom: 7.2,
  ),
  SpainRegionDef(
    id: 'cantabria',
    name: 'Cantabria',
    centerLat: 43.1828,
    centerLng: -3.9878,
    defaultZoom: 8.7,
  ),
  SpainRegionDef(
    id: 'castilla-la-mancha',
    name: 'Castilla-La Mancha',
    centerLat: 39.2796,
    centerLng: -3.0977,
    defaultZoom: 7.0,
  ),
  SpainRegionDef(
    id: 'castilla-y-leon',
    name: 'Castilla y León',
    centerLat: 41.6523,
    centerLng: -4.7245,
    defaultZoom: 6.9,
  ),
  SpainRegionDef(
    id: 'cataluna',
    name: 'Cataluña',
    centerLat: 41.8205,
    centerLng: 1.5495,
    defaultZoom: 7.5,
  ),
  SpainRegionDef(
    id: 'comunitat-valenciana',
    name: 'Comunitat Valenciana',
    centerLat: 39.4840,
    centerLng: -0.7533,
    defaultZoom: 7.4,
  ),
  SpainRegionDef(
    id: 'extremadura',
    name: 'Extremadura',
    centerLat: 39.4937,
    centerLng: -6.0679,
    defaultZoom: 7.4,
  ),
  SpainRegionDef(
    id: 'galicia',
    name: 'Galicia',
    centerLat: 42.5751,
    centerLng: -8.1339,
    defaultZoom: 7.6,
  ),
  SpainRegionDef(
    id: 'madrid',
    name: 'Comunidad de Madrid',
    centerLat: 40.4168,
    centerLng: -3.7038,
    defaultZoom: 8.8,
  ),
  SpainRegionDef(
    id: 'murcia',
    name: 'Región de Murcia',
    centerLat: 37.9922,
    centerLng: -1.1307,
    defaultZoom: 8.5,
  ),
];

/// Intenta inferir la región por el nombre de archivo `.pmtiles`.
SpainRegionDef? matchSpainRegionFromFilename(String filename) {
  final lower = filename.toLowerCase();
  for (final region in kSpainRegions) {
    final normalized = region.id.replaceAll('-', '_');
    if (lower.contains(region.id) || lower.contains(normalized)) {
      return region;
    }
  }
  return null;
}
