import 'dart:async';

import 'package:just_audio/just_audio.dart';

import 'package:radiomadhuban/data/services/audio/episode_engine.dart';

/// [EpisodeEngine] on top of just_audio, which also pauses for calls and
/// unplugged headphones and resumes after a call.
class JustAudioEpisodeEngine implements EpisodeEngine {
  final _player = AudioPlayer();

  @override
  Stream<({bool playing, PlayerPhase phase})> get states => _player
      .playerStateStream
      .where((state) => state.processingState != ProcessingState.idle)
      .map(
        (state) => (
          playing: state.playing,
          phase: switch (state.processingState) {
            ProcessingState.ready => PlayerPhase.ready,
            ProcessingState.completed => PlayerPhase.completed,
            _ => PlayerPhase.buffering,
          },
        ),
      );

  @override
  Stream<Duration> get positions => _player.positionStream;

  @override
  Stream<Duration?> get durations => _player.durationStream;

  @override
  Stream<void> get errors => _player.errorStream;

  @override
  Future<void> open(Uri url, {Duration from = Duration.zero}) async {
    // Otherwise the new file would start by itself.
    await _player.pause();
    await _player.setAudioSource(AudioSource.uri(url), initialPosition: from);
  }

  // just_audio's play() completes only when playback stops. Its errors also
  // arrive in [errors].
  @override
  void play() => unawaited(_player.play().catchError((Object _) {}));

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}
