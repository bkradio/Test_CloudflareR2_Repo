import 'dart:async';

import 'package:radiomadhuban/data/services/audio/episode_engine.dart';

/// An [EpisodeEngine] with no sound. Finish or fail each [opens] entry by
/// hand, and send events with the sinks.
class FakeEpisodeEngine implements EpisodeEngine {
  final state = StreamController<({bool playing, PlayerPhase phase})>.broadcast(
    sync: true,
  );
  final position = StreamController<Duration>.broadcast(sync: true);
  final duration = StreamController<Duration?>.broadcast(sync: true);
  final error = StreamController<void>.broadcast(sync: true);

  final List<({Uri url, Duration from, Completer<void> done})> opens = [];
  final List<Duration> seeks = [];
  bool playing = false;

  PlayerPhase _phase = PlayerPhase.ready;

  void emit(PlayerPhase phase) {
    _phase = phase;
    state.add((playing: playing, phase: phase));
  }

  @override
  Stream<({bool playing, PlayerPhase phase})> get states => state.stream;
  @override
  Stream<Duration> get positions => position.stream;
  @override
  Stream<Duration?> get durations => duration.stream;
  @override
  Stream<void> get errors => error.stream;

  @override
  Future<void> open(Uri url, {Duration from = Duration.zero}) {
    playing = false;
    final done = Completer<void>();
    opens.add((url: url, from: from, done: done));
    return done.future;
  }

  @override
  void play() {
    playing = true;
    emit(PlayerPhase.ready);
  }

  @override
  Future<void> pause() async {
    playing = false;
    // Later, as the real player does: it may be answering an event.
    await null;
    emit(_phase);
  }

  @override
  Future<void> seek(Duration position) async => seeks.add(position);

  @override
  Future<void> setSpeed(double value) async => speed = value;

  /// The last speed set.
  double speed = 1;

  @override
  Future<void> stop() async => playing = false;

  @override
  Future<void> dispose() async {}
}
