import 'package:flutter/foundation.dart';
import 'package:radiomadhuban/data/services/audio/episode_audio_service.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';

/// A player with no sound: Play plays at once. Use [set] for other states.
class FakeEpisodeAudioService implements EpisodeAudioService {
  @override
  final ValueNotifier<EpisodePlayback?> playback =
      ValueNotifier<EpisodePlayback?>(null);

  @override
  final ValueNotifier<Duration> position = ValueNotifier<Duration>(
    Duration.zero,
  );

  @override
  final ValueNotifier<Map<String, Duration>> places =
      ValueNotifier<Map<String, Duration>>({});

  @override
  final ValueNotifier<double> speed = ValueNotifier<double>(1);

  @override
  Future<void> setSpeed(double value) async => speed.value = value;

  final List<Uri> urls = [];

  void set(EpisodeStatus status) =>
      playback.value = playback.value!.copyWith(status: status);

  @override
  Future<void> playEpisode(Episode episode, Uri url, {Uri? artwork}) async {
    urls.add(url);
    playback.value = EpisodePlayback(
      episode: episode,
      status: EpisodeStatus.playing,
      duration: episode.duration,
      artwork: artwork,
    );
  }

  @override
  Future<void> play() async => set(EpisodeStatus.playing);

  @override
  Future<void> pause() async {
    if (playback.value != null) set(EpisodeStatus.paused);
  }

  @override
  Future<void> seek(Duration to) async => position.value = to;

  @override
  Future<void> rewind() async => position.value -= const Duration(seconds: 15);

  @override
  Future<void> fastForward() async =>
      position.value += const Duration(seconds: 30);

  @override
  Future<void> stop() async => playback.value = null;
}
