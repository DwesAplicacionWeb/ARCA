import 'package:flutter_test/flutter_test.dart';
import 'package:refugio_offline/core/zim/kiwix_opds_service.dart';

void main() {
  group('KiwixOpdsService', () {
    test('construye URL OPDS v2 filtrada en español', () {
      final uri = KiwixOpdsService.buildCatalogUri(
        language: 'spa',
        query: 'medicina',
        count: 25,
      );
      expect(uri.host, 'library.kiwix.org');
      expect(uri.path, '/catalog/v2/entries');
      expect(uri.queryParameters['lang'], 'spa');
      expect(uri.queryParameters['q'], 'medicina');
      expect(uri.queryParameters['count'], '25');
    });

    test('parsea entradas reales del XML Atom/OPDS v2 de Kiwix', () {
      const sampleXml = '''<?xml version="1.0" encoding="UTF-8"?>
<feed xmlns="http://www.w3.org/2005/Atom" xmlns:dc="http://purl.org/dc/terms/">
  <entry>
    <id>urn:uuid:c3c33ffa-d625-0c48-1528-fc7ec666e94d</id>
    <title>Vikidia</title>
    <updated>2026-09-08T00:00:00Z</updated>
    <summary>De Vikidia</summary>
    <language>spa</language>
    <name>vikidia_es_all</name>
    <flavour>maxi</flavour>
    <category>vikidia</category>
    <articleCount>10523</articleCount>
    <mediaCount>9926</mediaCount>
    <author><name>Vikidia</name></author>
    <link rel="http://opds-spec.org/acquisition/open-access" type="application/x-zim" href="https://lb.download.kiwix.org/zim/vikidia/vikidia_es_all_maxi_2026-09.zim" length="133548765" />
  </entry>
  <entry>
    <id>urn:uuid:inseguro</id>
    <title>HTTP Inseguro</title>
    <language>spa</language>
    <link rel="http://opds-spec.org/acquisition/open-access" type="application/x-zim" href="http://ejemplo.org/mal.zim" length="100" />
  </entry>
</feed>''';

      final entries = KiwixOpdsService.parseOpdsXml(sampleXml);
      expect(entries.length, 1);
      final e = entries.first;
      expect(e.title, 'Vikidia');
      expect(e.language, 'spa');
      expect(e.flavour, 'maxi');
      expect(e.articleCount, 10523);
      expect(e.mediaCount, 9926);
      expect(e.sizeBytes, 133548765);
      expect(e.updatedDate, '2026-09-08');
      expect(e.downloadUrl, startsWith('https://'));
    });

    test('excluye actores, baloncesto, fútbol y Venezuela del catálogo Kiwix', () {
      const sampleXml = '''<?xml version="1.0" encoding="UTF-8"?>
<feed xmlns="http://www.w3.org/2005/Atom">
  <entry>
    <id>1</id>
    <title>Actores de Wikipedia</title>
    <name>wikipedia_es_movies</name>
    <link rel="http://opds-spec.org/acquisition/open-access" type="application/x-zim" href="https://lb.download.kiwix.org/zim/a.zim" length="100" />
  </entry>
  <entry>
    <id>2</id>
    <title>Baloncesto</title>
    <name>wikipedia_es_basketball</name>
    <link rel="http://opds-spec.org/acquisition/open-access" type="application/x-zim" href="https://lb.download.kiwix.org/zim/b.zim" length="100" />
  </entry>
  <entry>
    <id>3</id>
    <title>Fútbol por Wikipedia</title>
    <name>wikipedia_es_football</name>
    <link rel="http://opds-spec.org/acquisition/open-access" type="application/x-zim" href="https://lb.download.kiwix.org/zim/c.zim" length="100" />
  </entry>
  <entry>
    <id>4</id>
    <title>Enciclopedia de Venezuela</title>
    <name>wikipedia_es_venezuela</name>
    <link rel="http://opds-spec.org/acquisition/open-access" type="application/x-zim" href="https://lb.download.kiwix.org/zim/d.zim" length="100" />
  </entry>
  <entry>
    <id>5</id>
    <title>Wikipedia Médica</title>
    <name>wikipedia_es_medicine</name>
    <link rel="http://opds-spec.org/acquisition/open-access" type="application/x-zim" href="https://lb.download.kiwix.org/zim/med.zim" length="100" />
  </entry>
</feed>''';

      final filtered = KiwixOpdsService.parseOpdsXml(sampleXml)
          .where((e) => !KiwixOpdsService.isExcludedEntry(e))
          .toList();
      expect(filtered.length, 1);
      expect(filtered.first.name, 'wikipedia_es_medicine');
    });
  });
}
