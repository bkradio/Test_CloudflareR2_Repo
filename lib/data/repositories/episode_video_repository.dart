import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/config/media_config.dart';
import 'package:radiomadhuban/data/services/video/episode_video_service.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';

/// Playing video recordings, as ViewModels see it.
class EpisodeVideoRepository {
  EpisodeVideoRepository(this._video, {this._baseUrl});

  final EpisodeVideoService _video;

  /// The bucket's address; null with the sample list, which has no files.
  final Uri? _baseUrl;

  ValueListenable<EpisodePlayback?> get playback => _video.playback;
  ValueListenable<Duration> get position => _video.position;
  ValueListenable<double> get aspectRatio => _video.aspectRatio;

  /// Opens and plays [episode]. [file] is the recording on the phone;
  /// without it, it is streamed.
  Future<void> open(Episode episode, {Uri? file}) async {
    final baseUrl = _baseUrl;
    if (baseUrl == null) return;
    await _video.open(
      episode,
      file ?? MediaConfig.fileUrl(baseUrl, episode.file),
    );
  }

  Future<void> play() => _video.play();
  Future<void> pause() => _video.pause();
  Future<void> seek(Duration position) => _video.seek(position);
  Future<void> close() => _video.close();
}
