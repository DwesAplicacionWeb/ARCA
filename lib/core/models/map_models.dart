/// Región cartográfica offline registrada (paquete `.pmtiles` local).
class MapRegionItem {
  const MapRegionItem({
    required this.id,
    required this.name,
    required this.filePath,
    required this.fileSize,
    required this.centerLat,
    required this.centerLng,
    required this.defaultZoom,
    required this.attribution,
    required this.sourceName,
    required this.addedAt,
  });

  final String id;
  final String name;
  final String filePath;
  final int fileSize;
  final double centerLat;
  final double centerLng;
  final double defaultZoom;
  final String attribution;
  final String sourceName;
  final DateTime addedAt;

  factory MapRegionItem.fromMap(Map<String, Object?> map) {
    return MapRegionItem(
      id: map['id']! as String,
      name: (map['name'] as String?) ?? 'Mapa offline',
      filePath: map['file_path']! as String,
      fileSize: (map['file_size'] as int?) ?? 0,
      centerLat: (map['center_lat'] as num?)?.toDouble() ?? 42.8125,
      centerLng: (map['center_lng'] as num?)?.toDouble() ?? -1.6458,
      defaultZoom: (map['default_zoom'] as num?)?.toDouble() ?? 8.5,
      attribution:
          (map['attribution'] as String?) ?? '© OpenStreetMap contributors',
      sourceName: (map['source_name'] as String?) ?? 'OpenStreetMap',
      addedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['added_at'] as int?) ?? 0,
      ),
    );
  }
}

/// Ubicación favorita guardada localmente con coordenadas GPS.
class MapFavoriteItem {
  const MapFavoriteItem({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.altitude,
    this.note = '',
    required this.createdAt,
  });

  final int id;
  final String name;
  final double latitude;
  final double longitude;
  final double? altitude;
  final String note;
  final DateTime createdAt;

  factory MapFavoriteItem.fromMap(Map<String, Object?> map) {
    return MapFavoriteItem(
      id: map['id']! as int,
      name: map['name']! as String,
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      altitude: (map['altitude'] as num?)?.toDouble(),
      note: (map['note'] as String?) ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
    );
  }
}

/// Ruta `.gpx` importada localmente para visualizar sobre el mapa offline.
class GpxTrackItem {
  const GpxTrackItem({
    required this.id,
    required this.name,
    required this.filePath,
    required this.pointCount,
    required this.distanceKm,
    this.startLat,
    this.startLng,
    required this.createdAt,
  });

  final int id;
  final String name;
  final String filePath;
  final int pointCount;
  final double distanceKm;
  final double? startLat;
  final double? startLng;
  final DateTime createdAt;

  factory GpxTrackItem.fromMap(Map<String, Object?> map) {
    return GpxTrackItem(
      id: map['id']! as int,
      name: map['name']! as String,
      filePath: map['file_path']! as String,
      pointCount: (map['point_count'] as int?) ?? 0,
      distanceKm: (map['distance_km'] as num?)?.toDouble() ?? 0.0,
      startLat: (map['start_lat'] as num?)?.toDouble(),
      startLng: (map['start_lng'] as num?)?.toDouble(),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
    );
  }
}
