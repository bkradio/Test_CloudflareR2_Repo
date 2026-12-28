import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:radiomadhuban/config/media_config.dart';
import 'package:radiomadhuban/data/services/episodes/catalog_source.dart';
import 'package:radiomadhuban/data/services/episodes/r2_catalog_source.dart';

Future<CatalogDownload> download(MockClientHandler handler) => R2CatalogSource(
  Uri.parse('https://bucket.test/radio/'),
  client: MockClient(handler),
).download();

void main() {
  test('reads catalog.json under the base address, Hindi included', () async {
    Uri? asked;
    final result = await download((request) async {
      asked = request.url;
      // No charset, as R2 may send it.
      return http.Response.bytes(
        utf8.encode(
          '{"version":1,"episodes":'
          '[{"id":"a","title":"नमूना","file":"audio/a.mp3"}]}',
        ),
        200,
        headers: {'content-type': 'application/octet-stream'},
      );
    });
    expect(asked, Uri.parse('https://bucket.test/radio/catalog.json'));
    expect(
      (result as CatalogDownloaded).catalog.episodes.single.title,
      'नमूना',
    );
  });

  test('no network is unreachable', () async {
    expect(
      await download((_) => throw http.ClientException('no network')),
      isA<CatalogUnreachable>(),
    );
  });

  test('a missing or broken file is rejected', () async {
    for (final response in [
      http.Response('not found', 404),
      http.Response('<html>', 200),
      http.Response('{"version":9,"episodes":[]}', 200),
    ]) {
      expect(await download((_) async => response), isA<CatalogRejected>());
    }
  });

  group('R2_BASE_URL', () {
    test('empty means none; a missing last slash is added', () {
      expect(MediaConfig.parseBaseUrl(' '), isNull);
      expect(
        MediaConfig.parseBaseUrl('https://pub-x.r2.dev'),
        Uri.parse('https://pub-x.r2.dev/'),
      );
    });

    test('anything but https is refused', () {
      for (final text in ['http://pub-x.r2.dev', 'pub-x.r2.dev', 'https://']) {
        expect(() => MediaConfig.parseBaseUrl(text), throwsFormatException);
      }
    });
  });
}
