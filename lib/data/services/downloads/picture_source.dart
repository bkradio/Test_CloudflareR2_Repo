import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'package:radiomadhuban/config/media_config.dart';
import 'package:radiomadhuban/data/services/logging/app_log.dart';

/// Fetches the picture kept beside a downloaded recording.
class PictureSource {
  PictureSource({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _log = AppLog('downloads');

  /// Null if it can't be had. Never throws: a recording is still worth
  /// keeping without its picture.
  Future<Uint8List?> fetch(Uri url) async {
    try {
      final response = await _client
          .get(url)
          .timeout(MediaConfig.pictureTimeout);
      if (response.statusCode == 200) return response.bodyBytes;
      _log.event('picture-refused', {'status': response.statusCode});
    } on Object catch (e) {
      _log.event('picture-failed', {'error': e.runtimeType});
    }
    return null;
  }
}
