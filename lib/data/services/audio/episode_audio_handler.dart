import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/data/services/audio/episode_audio_service.dart';
import 'package:radiomadhuban/data/services/audio/episode_controller.dart';
import 'package:radiomadhuban/data/services/audio/just_audio_episode_engine.dart';
import 'package:radiomadhuban/data/services/audio/listening_place_store.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';

/// What the lock screen and notification show. Every control's icon must be
/// listed in `android/app/src/main/res/raw/keep.xml`.
PlaybackState playbackStateFor(
  EpisodeStatus status,
  Duration position, {
  double speed = 1,
}) {
  return PlaybackState(
    controls: [
      MediaControl.rewind,
      status.wantsAudio ? MediaControl.pause : MediaControl.play,
      MediaControl.fastForward,
    ],
    androidCompactActionIndices: const [0, 1, 2],
    systemActions: const {MediaAction.seek},
    playing: status.wantsAudio,
    processingState: switch (status) {
      EpisodeStatus.loading => AudioProcessingState.buffering,
      EpisodeStatus.failed => AudioProcessingState.error,
      // Not `completed`: Play must stay on the lock screen to start again.
      EpisodeStatus.playing ||
      EpisodeStatus.paused ||
      EpisodeStatus.completed => AudioProcessingState.ready,
    },
    updatePosition: position,
    speed: speed,
  );
}

/// What the lock screen calls the recording.
MediaItem mediaItemFor(EpisodePlayback playback) => MediaItem(
  id: playback.episode.id,
  title: playback.episode.title,
  artist: playback.episode.rj,
  album: playback.episode.programme,
  duration: playback.duration,
  artUri: playback.artwork,
);

/// The bridge between the system's media controls and [EpisodeController].
/// Start it once, in `main.dart`.
class EpisodeAudioHandler extends BaseAudioHandler
    implements EpisodeAudioService {
  EpisodeAudioHandler._(this._controller) {
    _controller.playback.addListener(_publish);
  }

  static const _back = Duration(seconds: 15);
  static const _forward = Duration(seconds: 30);

  final EpisodeController _controller;

  static Future<EpisodeAudioHandler> start() async {
    final places = ListeningPlaceStore();
    await places.load();
    final handler = await AudioService.init(
      builder: () => EpisodeAudioHandler._(
        EpisodeController(JustAudioEpisodeEngine(), places: places),
      ),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.radiomadhuban.r2demo.playback',
        androidNotificationChannelName: 'Playback',
        // Not dismissible while playing; swipe away when paused.
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
        rewindInterval: _back,
        fastForwardInterval: _forward,
      ),
    );
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    return handler;
  }

  @override
  ValueListenable<EpisodePlayback?> get playback => _controller.playback;

  @override
  ValueListenable<Duration> get position => _controller.position;

  @override
  ValueListenable<Map<String, Duration>> get places => _controller.places;

  @override
  ValueListenable<double> get speed => _controller.speed;

  /// Also from the system's media controls.
  @override
  Future<void> setSpeed(double speed) async {
    await _controller.setSpeed(speed);
    _publish();
  }

  @override
  Future<void> playEpisode(Episode episode, Uri url, {Uri? artwork}) =>
      _controller.playEpisode(episode, url, artwork: artwork);

  @override
  Future<void> play() => _controller.play();

  @override
  Future<void> pause() => _controller.pause();

  @override
  Future<void> seek(Duration position) async {
    await _controller.seek(position);
    _publish();
  }

  @override
  Future<void> rewind() => seek(position.value - _back);

  @override
  Future<void> fastForward() => seek(position.value + _forward);

  /// The notification was swiped away, or the system asked us to stop.
  @override
  Future<void> stop() async {
    await _controller.stop();
    await super.stop();
  }

  void _publish() {
    final playback = _controller.playback.value;
    if (playback == null) return;
    final item = mediaItemFor(playback);
    final shown = mediaItem.value;
    if (shown?.id != item.id ||
        shown?.duration != item.duration ||
        shown?.artUri != item.artUri) {
      mediaItem.add(item);
    }
    playbackState.add(
      playbackStateFor(
        playback.status,
        _controller.position.value,
        speed: _controller.speed.value,
      ),
    );
  }
}
