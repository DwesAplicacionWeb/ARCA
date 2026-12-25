import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:refugio_offline/core/database/app_database.dart';
import 'package:refugio_offline/core/maps/gpx_parser_service.dart';
import 'package:refugio_offline/core/maps/pmtiles_style_builder.dart';
import 'package:refugio_offline/core/maps/spain_regions.dart';
import 'package:refugio_offline/core/models/map_models.dart';

void main() {
  group('Cartografía offline (Fase 4)', () {
    test('genera estilo MapLibre 100 % offline con pmtiles://file://', () {
      final styleStr = PmTilesStyleBuilder.buildOfflineStyleJson(
        '/data/user/0/com.refugiooffline.app/files/maps/navarra.pmtiles',
      );
      final parsed = jsonDecode(styleStr) as Map<String, Object?>;
      final sources = parsed['sources']! as Map<String, Object?>;
      final src = sources['offline_pmtiles']! as Map<String, Object?>;
      expect(
        src['url'],
        'pmtiles://file:///data/user/0/com.refugiooffline.app/files/maps/navarra.pmtiles',
      );
      expect(styleStr, isNot(contains('https://')));
      expect(styleStr, isNot(contains('http://')));
    });

    test('infiere regiones prioritarias de España por nombre de archivo', () {
      expect(matchSpainRegionFromFilename('navarra_2026.pmtiles')?.name, 'Navarra');
      expect(
        matchSpainRegionFromFilename('pais_vasco_ign.pmtiles')?.name,
        'País Vasco',
      );
      expect(
        matchSpainRegionFromFilename('la-rioja.pmtiles')?.name,
        'La Rioja',
      );
      expect(matchSpainRegionFromFilename('aragon.pmtiles')?.name, 'Aragón');
    });

    test('parsea un archivo GPX a GeoJSON y calcula distancia aproximada', () {
      const sampleGpx = '''
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="Refugio">
          <trk>
            <name>Sendero Pirineo</name>
            <trkseg>
              <trkpt lat="42.8125" lon="-1.6458"/>
              <trkpt lat="42.8225" lon="-1.6458"/>
            </trkseg>
          </trk>
        </gpx>
      ''';
      final parsed = GpxParserService.parseString(sampleGpx);
      expect(parsed.name, 'Sendero Pirineo');
      expect(parsed.pointCount, 2);
      expect(parsed.distanceKm, greaterThan(1.0));
      expect(parsed.distanceKm, lessThan(1.3));
      expect(parsed.geoJson['type'], 'FeatureCollection');
    });

    test('persiste regiones, favoritos y rutas GPX en SQLite v4', () {
      final db = AppDatabase.openInMemory(seedEssentialGuides: false);
      try {
        db.upsertMapRegion(
          MapRegionItem(
            id: 'navarra',
            name: 'Navarra',
            filePath: '/maps/navarra.pmtiles',
            fileSize: 85000000,
            centerLat: 42.6954,
            centerLng: -1.6761,
            defaultZoom: 8.6,
            attribution: '© OpenStreetMap contributors',
            sourceName: 'OpenStreetMap',
            addedAt: DateTime.now(),
          ),
        );
        expect(db.listMapRegions().length, 1);

        final favId = db.addMapFavorite(
          name: 'Fuente del monte',
          latitude: 42.81,
          longitude: -1.64,
        );
        expect(db.listMapFavorites().length, 1);
        db.deleteMapFavorite(favId);
        expect(db.listMapFavorites(), isEmpty);

        final trackId = db.upsertGpxTrack(
          name: 'Ruta 1',
          filePath: '/gpx/ruta1.gpx',
          pointCount: 42,
          distanceKm: 5.4,
          startLat: 42.8,
          startLng: -1.6,
        );
        expect(db.listGpxTracks().length, 1);
        db.deleteGpxTrack(trackId);
        expect(db.listGpxTracks(), isEmpty);
      } finally {
        db.close();
      }
    });
  });
}
