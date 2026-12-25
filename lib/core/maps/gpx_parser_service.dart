import 'dart:io';
import 'dart:math' as math;

import 'package:gpx/gpx.dart';

/// Resultado de analizar un archivo GPX local.
class ParsedGpxData {
  const ParsedGpxData({
    required this.name,
    required this.pointCount,
    required this.distanceKm,
    required this.geoJson,
    this.startLat,
    this.startLng,
  });

  final String name;
  final int pointCount;
  final double distanceKm;
  final Map<String, dynamic> geoJson;
  final double? startLat;
  final double? startLng;
}

/// Parsea archivos `.gpx` a GeoJSON y calcula estadísticas básicas sin conexión.
abstract final class GpxParserService {
  static Future<ParsedGpxData> parseFile(
    String filePath, {
    String? fallbackName,
  }) async {
    final content = await File(filePath).readAsString();
    return parseString(content, fallbackName: fallbackName ?? 'Ruta GPX');
  }

  static ParsedGpxData parseString(
    String xmlContent, {
    String fallbackName = 'Ruta GPX',
  }) {
    final gpx = GpxReader().fromString(xmlContent);
    final features = <Map<String, dynamic>>[];
    var totalPoints = 0;
    var totalKm = 0.0;
    double? firstLat;
    double? firstLng;

    for (final trk in gpx.trks) {
      for (final seg in trk.trksegs) {
        final coords = <List<double>>[];
        double? prevLat;
        double? prevLng;
        for (final pt in seg.trkpts) {
          final lat = pt.lat;
          final lon = pt.lon;
          if (lat == null || lon == null) continue;
          firstLat ??= lat;
          firstLng ??= lon;
          coords.add(<double>[lon, lat]);
          totalPoints++;
          if (prevLat != null && prevLng != null) {
            totalKm += haversineKm(prevLat, prevLng, lat, lon);
          }
          prevLat = lat;
          prevLng = lon;
        }
        if (coords.length >= 2) {
          features.add(<String, dynamic>{
            'type': 'Feature',
            'properties': <String, dynamic>{'name': trk.name ?? fallbackName},
            'geometry': <String, dynamic>{
              'type': 'LineString',
              'coordinates': coords,
            },
          });
        }
      }
    }

    for (final rte in gpx.rtes) {
      final coords = <List<double>>[];
      double? prevLat;
      double? prevLng;
      for (final pt in rte.rtepts) {
        final lat = pt.lat;
        final lon = pt.lon;
        if (lat == null || lon == null) continue;
        firstLat ??= lat;
        firstLng ??= lon;
        coords.add(<double>[lon, lat]);
        totalPoints++;
        if (prevLat != null && prevLng != null) {
          totalKm += haversineKm(prevLat, prevLng, lat, lon);
        }
        prevLat = lat;
        prevLng = lon;
      }
      if (coords.length >= 2) {
        features.add(<String, dynamic>{
          'type': 'Feature',
          'properties': <String, dynamic>{'name': rte.name ?? fallbackName},
          'geometry': <String, dynamic>{
            'type': 'LineString',
            'coordinates': coords,
          },
        });
      }
    }

    for (final wpt in gpx.wpts) {
      final lat = wpt.lat;
      final lon = wpt.lon;
      if (lat == null || lon == null) continue;
      firstLat ??= lat;
      firstLng ??= lon;
      totalPoints++;
      features.add(<String, dynamic>{
        'type': 'Feature',
        'properties': <String, dynamic>{'name': wpt.name ?? 'Punto'},
        'geometry': <String, dynamic>{
          'type': 'Point',
          'coordinates': <double>[lon, lat],
        },
      });
    }

    final metadataName = gpx.metadata?.name?.trim();
    final firstTrackName =
        gpx.trks.isNotEmpty ? gpx.trks.first.name?.trim() : null;
    final resolvedName = (metadataName != null && metadataName.isNotEmpty)
        ? metadataName
        : (firstTrackName != null && firstTrackName.isNotEmpty)
            ? firstTrackName
            : fallbackName;

    return ParsedGpxData(
      name: resolvedName,
      pointCount: totalPoints,
      distanceKm: totalKm,
      startLat: firstLat,
      startLng: firstLng,
      geoJson: <String, dynamic>{
        'type': 'FeatureCollection',
        'features': features,
      },
    );
  }

  /// Distancia aproximada en kilómetros entre dos coordenadas WGS84.
  static double haversineKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusKm = 6371.0;
    final dLat = _toRad(lat2 - lat1);
    final dLon = _toRad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRad(lat1)) *
            math.cos(_toRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  static double _toRad(double deg) => deg * math.pi / 180.0;
}
