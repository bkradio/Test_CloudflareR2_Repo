import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';

/// The app's one player, as the rest of the app sees it. The real one is
/// `EpisodeAudioHandler`; tests use a fake.
///
/// At the move to the main app, its `RadioAudioHandler` implements this too.
abstract interface class EpisodeAudioService {
  /// The state the screen and the lock screen both follow.
  ValueListenable<EpisodePlayback?> get playback;
  ValueListenable<Duration> get position;

  /// How far the listener got in each unfinished recording, by episode id,
  /// the latest last.
  ValueListenable<Map<String, Duration>> get places;

  /// 1 is the normal speed.
  ValueListenable<double> get speed;
  Future<void> setSpeed(double speed);

  /// [artwork] is the picture for the lock screen.
  Future<void> playEpisode(Episode episode, Uri url, {Uri? artwork});
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> rewind();
  Future<void> fastForward();

  /// Lets go of the recording: [playback] becomes null.
  Future<void> stop();
}
