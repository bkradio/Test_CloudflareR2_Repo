import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/data/repositories/episode_download_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_player_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_share_repository.dart';
import 'package:radiomadhuban/data/repositories/library_repository.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';

/// The player at the bottom, and each row's play button.
class EpisodePlayerViewModel extends ChangeNotifier {
  EpisodePlayerViewModel({
    required this._player,
    required this._downloads,
    required this._library,
    required this._share,
  }) {
    _player.playback.addListener(notifyListeners);
    _player.speed.addListener(notifyListeners);
    _library.liked.addListener(notifyListeners);
  }

  final EpisodePlayerRepository _player;
  final EpisodeDownloadRepository _downloads;
  final LibraryRepository _library;
  final EpisodeShareRepository _share;

  /// The speeds to choose from (OND-11).
  static const speeds = [0.75, 1.0, 1.25, 1.5, 2.0];

  double get speed => _player.speed.value;
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  bool isLiked(Episode episode) => _library.liked.value.contains(episode.id);
  Future<void> toggleLike(Episode episode) => _library.toggleLike(episode.id);

  /// [origin] is where the button is, for the iPad.
  Future<void> share(Episode episode, {Rect? origin}) =>
      _share.share(episode, origin: origin);

  /// False with the sample list, which has no files behind it.
  bool get canPlay => _player.canPlay;

  /// Null until a recording is chosen.
  EpisodePlayback? get playback => _player.playback.value;

  /// Not part of [notifyListeners]: only the seek bar follows it.
  ValueListenable<Duration> get position => _player.position;

  /// The status of [episode] if it is the chosen one, else null.
  EpisodeStatus? statusOf(Episode episode) =>
      playback?.episode.id == episode.id ? playback?.status : null;

  /// A downloaded recording plays from the phone, so it works offline.
  Future<void> toggle(Episode episode) => statusOf(episode)?.wantsAudio ?? false
      ? _player.pause()
      : _player.playEpisode(
          episode,
          file: _downloads.fileOf(episode),
          artwork: _downloads.artworkOf(episode),
        );

  Future<void> seek(Duration position) => _player.seek(position);
  Future<void> back() => _player.back();
  Future<void> forward() => _player.forward();

  @override
  void dispose() {
    _player.playback.removeListener(notifyListeners);
    _player.speed.removeListener(notifyListeners);
    _library.liked.removeListener(notifyListeners);
    super.dispose();
  }
}
