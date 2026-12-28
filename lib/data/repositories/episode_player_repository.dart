import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/config/media_config.dart';
import 'package:radiomadhuban/data/services/audio/episode_audio_service.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';

/// Playing recordings, as ViewModels see it. The audio service holds the
/// state, because the lock screen changes it too.
class EpisodePlayerRepository {
  EpisodePlayerRepository(this._audio, {this._baseUrl});

  final EpisodeAudioService _audio;

  /// The bucket's address; null with the sample list, which has no files.
  final Uri? _baseUrl;

  bool get canPlay => _baseUrl != null;

  ValueListenable<EpisodePlayback?> get playback => _audio.playback;
  ValueListenable<Duration> get position => _audio.position;

  /// How far the listener got in each unfinished recording, by episode id,
  /// the latest last.
  ValueListenable<Map<String, Duration>> get places => _audio.places;

  ValueListenable<double> get speed => _audio.speed;
  Future<void> setSpeed(double speed) => _audio.setSpeed(speed);

  /// Plays [episode], or carries on if it is the one paused. [file] is the
  /// recording on the phone; without it, it is streamed. The same
  /// goes for [artwork], its picture.
  Future<void> playEpisode(Episode episode, {Uri? file, Uri? artwork}) async {
    final baseUrl = _baseUrl;
    if (baseUrl == null) return;
    await _audio.playEpisode(
      episode,
      file ?? MediaConfig.fileUrl(baseUrl, episode.file),
      artwork:
          artwork ??
          switch (episode.artwork) {
            null => null,
            final path => MediaConfig.fileUrl(baseUrl, path),
          },
    );
  }

  Future<void> play() => _audio.play();
  Future<void> pause() => _audio.pause();
  Future<void> stop() => _audio.stop();
  Future<void> seek(Duration position) => _audio.seek(position);
  Future<void> back() => _audio.rewind();
  Future<void> forward() => _audio.fastForward();
}
