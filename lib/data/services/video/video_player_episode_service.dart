import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

import 'package:radiomadhuban/data/services/logging/app_log.dart';
import 'package:radiomadhuban/data/services/video/episode_video_service.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';

/// [EpisodeVideoService] on the `video_player` plugin. The plugin pauses the
/// video when the app goes to the background.
class VideoPlayerEpisodeService implements EpisodeVideoService {
  /// A file that takes longer than this to open has failed.
  static const openTimeout = Duration(seconds: 30);

  static const _log = AppLog('video');

  final _playback = ValueNotifier<EpisodePlayback?>(null);
  final _position = ValueNotifier<Duration>(Duration.zero);
  final _aspectRatio = ValueNotifier<double>(16 / 9);

  VideoPlayerController? _controller;
  Uri? _url;

  @override
  ValueListenable<EpisodePlayback?> get playback => _playback;

  @override
  ValueListenable<Duration> get position => _position;

  @override
  ValueListenable<double> get aspectRatio => _aspectRatio;

  @override
  Future<void> open(Episode episode, Uri url) {
    _url = url;
    _position.value = Duration.zero;
    _aspectRatio.value = 16 / 9;
    _playback.value = EpisodePlayback(
      episode: episode,
      status: EpisodeStatus.loading,
      duration: episode.duration,
    );
    return _open();
  }

  @override
  Future<void> play() async {
    if (_playback.value?.status == EpisodeStatus.failed) {
      await _open();
    } else {
      // At the end, the plugin starts again by itself.
      await _controller?.play();
    }
  }

  @override
  Future<void> pause() async => _controller?.pause();

  @override
  Future<void> seek(Duration position) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    _position.value = position;
    await controller.seekTo(position);
  }

  @override
  Future<void> close() async {
    _url = null;
    _playback.value = null;
    _position.value = Duration.zero;
    await _release();
  }

  @override
  Widget buildSurface() => switch (_controller) {
    final controller? when controller.value.isInitialized => VideoPlayer(
      controller,
    ),
    _ => const SizedBox.expand(),
  };

  /// Opens [_url] from [_position]: the start, or where it failed.
  Future<void> _open() async {
    final url = _url;
    if (url == null) return;
    final from = _position.value;
    _setStatus(EpisodeStatus.loading);
    final controller = url.isScheme('file')
        ? VideoPlayerController.file(File.fromUri(url))
        : VideoPlayerController.networkUrl(url);
    final old = _release();
    _controller = controller;
    await old;
    try {
      await controller.initialize().timeout(openTimeout);
      if (_controller != controller) return;
      _aspectRatio.value = controller.value.aspectRatio;
      if (from > Duration.zero) await controller.seekTo(from);
      if (_controller != controller) return;
      controller.addListener(() => _onValue(controller));
      await controller.play();
    } on Object catch (e) {
      if (_controller != controller) return;
      _log.event('open-failed', {'error': e.runtimeType});
      _setStatus(EpisodeStatus.failed);
      await _release();
    }
  }

  Future<void> _release() async {
    final controller = _controller;
    _controller = null;
    await controller?.dispose();
  }

  void _onValue(VideoPlayerController controller) {
    if (_controller != controller) return;
    final value = controller.value;
    final playback = _playback.value;
    if (playback == null || playback.status == EpisodeStatus.failed) return;
    if (value.hasError) {
      _log.event('play-failed');
      _setStatus(EpisodeStatus.failed);
      return;
    }
    _position.value = value.position;
    _playback.value = playback.copyWith(
      duration: value.duration > Duration.zero ? value.duration : null,
      status: switch (value) {
        _ when value.isCompleted => EpisodeStatus.completed,
        _ when !value.isPlaying => EpisodeStatus.paused,
        _ when value.isBuffering => EpisodeStatus.loading,
        _ => EpisodeStatus.playing,
      },
    );
  }

  void _setStatus(EpisodeStatus status) =>
      _playback.value = _playback.value?.copyWith(status: status);
}
