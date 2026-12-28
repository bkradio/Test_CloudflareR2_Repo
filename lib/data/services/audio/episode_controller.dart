import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/data/services/audio/episode_engine.dart';
import 'package:radiomadhuban/data/services/audio/listening_place_store.dart';
import 'package:radiomadhuban/data/services/logging/app_log.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';

/// The rules for playing a recording, free of plugins so each can be tested.
/// The counterpart of the main app's `LiveRadioController`.
class EpisodeController {
  EpisodeController(this._engine, {required this._places}) {
    _subs = [
      _engine.states.listen(_onState),
      _engine.positions.listen(_onPosition),
      _engine.durations.listen(_onDuration),
      _engine.errors.listen((_) => _onError()),
    ];
  }

  /// A file that takes longer than this to open has failed.
  static const openTimeout = Duration(seconds: 30);

  /// How far a recording plays before its place is saved again.
  static const keepEvery = Duration(seconds: 10);

  /// A recording left this close to its end counts as played (OND-12), and
  /// starts again from the beginning.
  static const nearEnd = Duration(seconds: 30);

  static const _log = AppLog('episode');

  final EpisodeEngine _engine;
  final ListeningPlaceStore _places;
  late final List<StreamSubscription<Object?>> _subs;

  final _playback = ValueNotifier<EpisodePlayback?>(null);
  final _position = ValueNotifier<Duration>(Duration.zero);

  /// The chosen recording, or null before the first and after [stop].
  ValueListenable<EpisodePlayback?> get playback => _playback;
  ValueListenable<Duration> get position => _position;
  ValueListenable<Map<String, Duration>> get places => _places.places;

  final _speed = ValueNotifier<double>(1);
  ValueListenable<double> get speed => _speed;

  Future<void> setSpeed(double speed) async {
    _speed.value = speed;
    await _engine.setSpeed(speed);
  }

  Uri? _url;

  /// Goes up with each file opened, so a slow one that was replaced can't
  /// change anything when it finally answers.
  int _generation = 0;

  /// While a file opens, the engine's own events are about the change-over
  /// and are ignored.
  bool _opening = false;
  bool _playWhenOpen = false;

  /// Where the place was last saved.
  Duration _keptAt = Duration.zero;

  /// Plays [episode] from where the listener stopped last time. If it is already the chosen one, the
  /// same as [play]; from a new [url], such as its finished download, it
  /// carries on at the same place.
  Future<void> playEpisode(Episode episode, Uri url, {Uri? artwork}) {
    final current = _playback.value;
    final same = current?.episode.id == episode.id;
    if (same && _url == url) return play();
    _url = url;
    if (!same) {
      _keepPlace();
      _position.value = _placeOf(episode);
      _keptAt = _position.value;
    } else if (current?.status == EpisodeStatus.completed) {
      _position.value = Duration.zero;
    }
    _playback.value = EpisodePlayback(
      episode: episode,
      status: EpisodeStatus.loading,
      duration: episode.duration,
      artwork: artwork,
    );
    return _open();
  }

  Future<void> play() async {
    final status = _playback.value?.status;
    if (status == null || status.wantsAudio) return;
    if (_opening) {
      _playWhenOpen = true;
      _setStatus(EpisodeStatus.loading);
    } else if (status == EpisodeStatus.failed) {
      await _open();
    } else {
      if (status == EpisodeStatus.completed) await seek(Duration.zero);
      _engine.play();
    }
  }

  Future<void> pause() async {
    if (!(_playback.value?.status.wantsAudio ?? false)) return;
    if (_opening) {
      _playWhenOpen = false;
      _setStatus(EpisodeStatus.paused);
    } else {
      await _engine.pause();
    }
  }

  /// Moves to [target], kept inside the recording.
  Future<void> seek(Duration target) async {
    final playback = _playback.value;
    if (playback == null) return;
    var to = target < Duration.zero ? Duration.zero : target;
    final end = playback.duration;
    if (end != null && to > end) to = end;
    _position.value = to;
    _keepPlace();
    // While opening or after a failure there is no file to move in; opening
    // starts from [position].
    if (_opening || playback.status == EpisodeStatus.failed) return;
    await _engine.seek(to);
  }

  /// Lets go of the recording.
  Future<void> stop() async {
    _keepPlace();
    _generation++;
    _opening = false;
    _url = null;
    _playback.value = null;
    _position.value = Duration.zero;
    await _engine.stop();
  }

  Future<void> dispose() async {
    for (final sub in _subs) {
      await sub.cancel();
    }
    await _engine.dispose();
  }

  Future<void> _open() async {
    final generation = ++_generation;
    _opening = true;
    _playWhenOpen = true;
    _setStatus(EpisodeStatus.loading);
    final from = _position.value;
    try {
      await _engine.open(_url!, from: from).timeout(openTimeout);
    } on Object catch (e) {
      if (generation != _generation) return;
      _log.event('open-failed', {'error': e.runtimeType});
      _opening = false;
      _setStatus(EpisodeStatus.failed);
      return;
    }
    if (generation != _generation) return;
    _opening = false;
    // Moved while it was opening.
    if (_position.value != from) await _engine.seek(_position.value);
    if (generation != _generation) return;
    if (_playWhenOpen) {
      _engine.play();
    } else {
      _setStatus(EpisodeStatus.paused);
    }
  }

  void _onState(({bool playing, PlayerPhase phase}) state) {
    if (!_listening) return;
    if (state.phase == PlayerPhase.completed) {
      if (_playback.value!.status == EpisodeStatus.completed) return;
      _setStatus(EpisodeStatus.completed);
      // The engine still counts as playing at the end, and would start by
      // itself on the next seek.
      unawaited(_engine.pause());
      return;
    }
    _setStatus(switch (state) {
      (playing: false, phase: _) => EpisodeStatus.paused,
      (playing: true, phase: PlayerPhase.ready) => EpisodeStatus.playing,
      _ => EpisodeStatus.loading,
    });
  }

  void _onPosition(Duration position) {
    if (!_listening) return;
    _position.value = position;
    if ((position - _keptAt).abs() >= keepEvery) _keepPlace();
  }

  /// Saves the place in the chosen recording, or clears it at the end.
  void _keepPlace() {
    final playback = _playback.value;
    if (playback == null) return;
    _keptAt = _position.value;
    unawaited(
      playback.status == EpisodeStatus.completed
          ? _places.forget(playback.episode.id)
          : _places.keep(playback.episode.id, _position.value),
    );
  }

  Duration _placeOf(Episode episode) {
    final place = _places.placeOf(episode.id);
    final length = episode.duration;
    return length != null && place > length - nearEnd ? Duration.zero : place;
  }

  /// Also taken while opening, when the engine first reads it. An older
  /// file's length is replaced as soon as the new one is known.
  void _onDuration(Duration? duration) {
    final playback = _playback.value;
    if (playback == null || duration == null) return;
    _playback.value = playback.copyWith(duration: duration);
  }

  void _onError() {
    if (!_listening) return;
    _log.event('play-failed');
    _setStatus(EpisodeStatus.failed);
  }

  bool get _listening =>
      !_opening &&
      _playback.value != null &&
      _playback.value!.status != EpisodeStatus.failed;

  void _setStatus(EpisodeStatus status) {
    final playback = _playback.value;
    if (playback == null) return;
    if (playback.status != status) _log.event('state ${status.name}');
    _playback.value = playback.copyWith(status: status);
    if (playback.status != status && !status.wantsAudio) _keepPlace();
  }
}
