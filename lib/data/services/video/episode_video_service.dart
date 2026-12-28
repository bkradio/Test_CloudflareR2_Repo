import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';

/// The app's one video player, as the rest of the app sees it. The real one
/// is `VideoPlayerEpisodeService`; tests use a fake.
abstract interface class EpisodeVideoService {
  /// Null while no video is open.
  ValueListenable<EpisodePlayback?> get playback;
  ValueListenable<Duration> get position;

  /// Width divided by height.
  ValueListenable<double> get aspectRatio;

  /// Opens [episode] and plays it. Any other video is closed.
  Future<void> open(Episode episode, Uri url);

  /// Carries on, starts again after the end, or tries again after a failure.
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> close();

  /// The moving picture. The UI gets it as a `VideoSurface`, because it may
  /// not import services.
  Widget buildSurface();
}
