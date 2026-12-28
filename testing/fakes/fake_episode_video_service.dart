import 'package:flutter/widgets.dart';
import 'package:radiomadhuban/data/services/video/episode_video_service.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';

/// A video player with no picture: Play plays at once.
class FakeEpisodeVideoService implements EpisodeVideoService {
  @override
  final ValueNotifier<EpisodePlayback?> playback =
      ValueNotifier<EpisodePlayback?>(null);

  @override
  final ValueNotifier<Duration> position = ValueNotifier<Duration>(
    Duration.zero,
  );

  @override
  final ValueNotifier<double> aspectRatio = ValueNotifier<double>(16 / 9);

  final List<Uri> urls = [];

  void set(EpisodeStatus status) =>
      playback.value = playback.value!.copyWith(status: status);

  @override
  Future<void> open(Episode episode, Uri url) async {
    urls.add(url);
    playback.value = EpisodePlayback(
      episode: episode,
      status: EpisodeStatus.playing,
      duration: episode.duration,
    );
  }

  @override
  Future<void> play() async => set(EpisodeStatus.playing);

  @override
  Future<void> pause() async => set(EpisodeStatus.paused);

  @override
  Future<void> seek(Duration to) async => position.value = to;

  @override
  Future<void> close() async => playback.value = null;

  @override
  Widget buildSurface() => const SizedBox.expand();
}
