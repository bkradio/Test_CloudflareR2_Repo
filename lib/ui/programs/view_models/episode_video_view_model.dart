import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/data/repositories/episode_download_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_player_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_video_repository.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';

/// The video page. Opens the video with the page and closes it with it.
///
/// Opened from Following or Downloads it has no program. The details kept
/// with a download are enough.
class EpisodeVideoViewModel extends ChangeNotifier {
  EpisodeVideoViewModel({
    required EpisodeRepository episodes,
    required EpisodeDownloadRepository downloads,
    required EpisodePlayerRepository player,
    required this._video,
    required String? programKey,
    required String episodeId,
  }) : episode = programKey == null
           ? downloads.downloads.value[episodeId]?.episode ??
                 episodes.state.value.catalog?.byId()[episodeId]
           : _find(episodes, programKey, episodeId) {
    _video.playback.addListener(notifyListeners);
    _video.aspectRatio.addListener(notifyListeners);
    final episode = this.episode;
    if (episode == null) return;
    unawaited(_open(episode, player, downloads.fileOf(episode)));
  }

  final EpisodeVideoRepository _video;
  bool _disposed = false;

  /// Null if the catalogue has no such recording.
  final Episode? episode;

  /// Null until the video begins to open.
  EpisodePlayback? get playback => _video.playback.value;
  double get aspectRatio => _video.aspectRatio.value;

  /// Not part of [notifyListeners]: only the seek bar follows it.
  ValueListenable<Duration> get position => _video.position;

  Future<void> toggle() =>
      playback?.status.wantsAudio ?? false ? _video.pause() : _video.play();
  Future<void> seek(Duration position) => _video.seek(position);

  Future<void> _open(
    Episode episode,
    EpisodePlayerRepository player,
    Uri? file,
  ) async {
    // The page is still being built, and this changes what others show.
    await null;
    if (_disposed) return;
    // One recording at a time.
    await player.pause();
    if (_disposed) return;
    await _video.open(episode, file: file);
  }

  static Episode? _find(
    EpisodeRepository episodes,
    String programKey,
    String episodeId,
  ) {
    final recordings = episodes.state.value.catalog?.withKey(programKey);
    for (final episode in recordings?.episodes ?? const <Episode>[]) {
      if (episode.id == episodeId) return episode;
    }
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    _video.playback.removeListener(notifyListeners);
    _video.aspectRatio.removeListener(notifyListeners);
    unawaited(_video.close());
    super.dispose();
  }
}
