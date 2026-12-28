import 'dart:ui' show Rect;

import 'package:radiomadhuban/config/media_config.dart';
import 'package:radiomadhuban/data/services/share/share_service.dart';
import 'package:radiomadhuban/domain/models/episode.dart';

/// Sharing a recording (the main app's OND-17).
class EpisodeShareRepository {
  EpisodeShareRepository(this._share, {this._baseUrl});

  final ShareService _share;

  /// The bucket's address; null with the sample list, which has no files.
  final Uri? _baseUrl;

  bool get canShare => _baseUrl != null;

  /// Opens the share sheet with the name and public address of [episode],
  /// at [origin] on an iPad.
  Future<void> share(Episode episode, {Rect? origin}) async {
    final baseUrl = _baseUrl;
    if (baseUrl == null) return;
    final name = [episode.title, ?episode.programme].join(' · ');
    final url = MediaConfig.fileUrl(baseUrl, episode.file);
    await _share.shareText('$name\n$url', origin: origin);
  }
}
