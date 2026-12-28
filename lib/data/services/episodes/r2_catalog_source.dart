import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'package:radiomadhuban/config/media_config.dart';
import 'package:radiomadhuban/data/services/episodes/catalog_source.dart';
import 'package:radiomadhuban/data/services/logging/app_log.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';

/// Downloads `catalog.json` from the public R2 bucket at [_baseUrl].
class R2CatalogSource implements CatalogSource {
  R2CatalogSource(this._baseUrl, {http.Client? client})
    : _client = client ?? http.Client();

  final Uri _baseUrl;
  final http.Client _client;

  static const _log = AppLog('episodes');

  @override
  Future<CatalogDownload> download() async {
    final http.Response response;
    try {
      response = await _client
          .get(_baseUrl.resolve(MediaConfig.catalogFile))
          .timeout(MediaConfig.catalogTimeout);
    } on Object catch (e) {
      _log.event('download-failed', {'error': e.runtimeType});
      return const CatalogUnreachable();
    }
    if (response.statusCode != 200) {
      _log.event('refused', {'status': response.statusCode});
      return const CatalogRejected();
    }
    try {
      final catalog = await _parse(response.bodyBytes);
      _log.event('loaded', {
        'source': 'r2',
        'episodes': catalog.episodes.length,
        'skipped': catalog.skipped,
      });
      return CatalogDownloaded(catalog);
    } on Object catch (e) {
      _log.event('bad-data', {'source': 'r2', 'error': e.runtimeType});
      return const CatalogRejected();
    }
  }

  /// Away from the UI thread: a catalogue with thousands of files would
  /// freeze the screen. From the bytes, because R2 may send no charset and
  /// titles can be in Hindi.
  static Future<EpisodeCatalog> _parse(Uint8List bytes) => Isolate.run(
    () => EpisodeCatalog.fromJson(jsonDecode(utf8.decode(bytes))),
  );
}
