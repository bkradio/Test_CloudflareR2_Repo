/// Where the player is with the file it holds.
enum PlayerPhase { buffering, ready, completed }

/// The small slice of a media player that [EpisodeController] needs. The
/// real one wraps just_audio; tests use a fake.
abstract interface class EpisodeEngine {
  /// [playing] is what was asked for, also while buffering. It turns false
  /// by itself when a call comes in or headphones are unplugged.
  Stream<({bool playing, PlayerPhase phase})> get states;
  Stream<Duration> get positions;
  Stream<Duration?> get durations;

  /// One event each time playing stops with an error.
  Stream<void> get errors;

  /// Drops the file it holds and opens [url] at [from], paused. Throws if
  /// it can't be opened.
  Future<void> open(Uri url, {Duration from = Duration.zero});

  void play();
  Future<void> pause();
  Future<void> seek(Duration position);

  /// Stays for the files opened later.
  Future<void> setSpeed(double speed);

  /// Stops and lets go of the file.
  Future<void> stop();
  Future<void> dispose();
}
