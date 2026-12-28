import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/domain/models/episode.dart';

/// What the player is doing with the chosen recording.
enum EpisodeStatus {
  /// Opening the file, or waiting for more of it.
  loading,
  playing,
  paused,

  /// Played to the end. Play starts it again.
  completed,

  /// Could not be opened, or stopped with an error. Play tries again from
  /// the same place.
  failed;

  /// Whether the button should offer Pause.
  bool get wantsAudio => this == loading || this == playing;
}

/// The chosen recording and its state. The position is separate, because it
/// changes many times a second.
@immutable
class EpisodePlayback {
  const EpisodePlayback({
    required this.episode,
    required this.status,
    this.duration,
    this.artwork,
  });

  final Episode episode;
  final EpisodeStatus status;

  /// From the file once it is open, before that from the catalogue.
  final Duration? duration;

  /// Where its picture is, for the player and the lock screen.
  final Uri? artwork;

  EpisodePlayback copyWith({EpisodeStatus? status, Duration? duration}) =>
      EpisodePlayback(
        episode: episode,
        status: status ?? this.status,
        duration: duration ?? this.duration,
        artwork: artwork,
      );

  @override
  bool operator ==(Object other) =>
      other is EpisodePlayback &&
      other.episode.id == episode.id &&
      other.status == status &&
      other.duration == duration &&
      other.artwork == artwork;

  @override
  int get hashCode => Object.hash(episode.id, status, duration, artwork);

  @override
  String toString() =>
      'EpisodePlayback(${episode.id}, ${status.name}, $duration)';
}
