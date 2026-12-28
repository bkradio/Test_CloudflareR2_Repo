import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:radiomadhuban/data/services/audio/episode_controller.dart';
import 'package:radiomadhuban/data/services/audio/episode_engine.dart';
import 'package:radiomadhuban/data/services/audio/listening_place_store.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../testing/fakes/fake_episode_engine.dart';

void main() {
  const a = Episode(
    id: 'a',
    title: 'A',
    file: 'a.mp3',
    duration: Duration(minutes: 10),
  );
  const b = Episode(id: 'b', title: 'B', file: 'b.mp3');
  final urlA = Uri.parse('https://bucket.test/a.mp3');
  final urlB = Uri.parse('https://bucket.test/b.mp3');

  late FakeEpisodeEngine engine;
  late EpisodeController controller;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    engine = FakeEpisodeEngine();
    controller = EpisodeController(engine, places: ListeningPlaceStore());
  });

  EpisodeStatus? status() => controller.playback.value?.status;

  Future<void> start() async {
    final playing = controller.playEpisode(a, urlA);
    engine.opens.last.done.complete();
    await playing;
  }

  test('loads, then plays, pauses and carries on', () async {
    final playing = controller.playEpisode(a, urlA);
    expect(status(), EpisodeStatus.loading);
    engine.opens.single.done.complete();
    await playing;
    expect(status(), EpisodeStatus.playing);
    await controller.pause();
    expect(status(), EpisodeStatus.paused);
    await controller.playEpisode(a, urlA);
    expect(status(), EpisodeStatus.playing);
    expect(engine.opens, hasLength(1));
  });

  test('the speed reaches the player', () async {
    await start();
    await controller.setSpeed(1.5);
    expect(engine.speed, 1.5);
    expect(controller.speed.value, 1.5);
  });

  test('a slow recording that was replaced changes nothing', () async {
    final first = controller.playEpisode(a, urlA);
    final second = controller.playEpisode(b, urlB);
    engine.opens.first.done.completeError(StateError('interrupted'));
    await first;
    expect(status(), EpisodeStatus.loading);
    engine.opens.last.done.complete();
    await second;
    expect(controller.playback.value!.episode, b);
    expect(status(), EpisodeStatus.playing);
  });

  test('Pause while loading means it opens silent', () async {
    final playing = controller.playEpisode(a, urlA);
    await controller.pause();
    engine.opens.single.done.complete();
    await playing;
    expect(status(), EpisodeStatus.paused);
    expect(engine.playing, isFalse);
  });

  test('a failure keeps the place, and Play tries again there', () async {
    await start();
    engine.position.add(const Duration(minutes: 3));
    engine.error.add(null);
    expect(status(), EpisodeStatus.failed);
    engine.position.add(Duration.zero);
    final retry = controller.play();
    expect(engine.opens.last.from, const Duration(minutes: 3));
    engine.opens.last.done.complete();
    await retry;
    expect(status(), EpisodeStatus.playing);
  });

  test('a file that cannot be opened has failed', () async {
    final playing = controller.playEpisode(a, urlA);
    engine.opens.single.done.completeError(StateError('404'));
    await playing;
    expect(status(), EpisodeStatus.failed);
  });

  test('at the end it stops, and Play starts again', () async {
    await start();
    engine.emit(PlayerPhase.completed);
    expect(engine.playing, isFalse);
    await controller.play();
    expect(engine.seeks, [Duration.zero]);
    expect(status(), EpisodeStatus.playing);
  });

  test('a stall shows loading; a phone call shows paused', () async {
    await start();
    engine.emit(PlayerPhase.buffering);
    expect(status(), EpisodeStatus.loading);
    engine.playing = false;
    engine.emit(PlayerPhase.ready);
    expect(status(), EpisodeStatus.paused);
  });

  test('seeking stays inside the recording', () async {
    await start();
    await controller.seek(const Duration(hours: 1));
    await controller.seek(const Duration(seconds: -5));
    expect(engine.seeks, [const Duration(minutes: 10), Duration.zero]);
  });

  test("the file's own length replaces the catalogue's", () async {
    await start();
    engine.duration.add(const Duration(minutes: 9));
    expect(controller.playback.value!.duration, const Duration(minutes: 9));
  });

  test('stop lets go of the recording', () async {
    await start();
    await controller.stop();
    expect(controller.playback.value, isNull);
    engine.emit(PlayerPhase.ready);
    expect(controller.playback.value, isNull);
  });

  test('a finished download carries on where the stream was', () async {
    final file = Uri.file('/phone/a.mp3');
    unawaited(controller.playEpisode(a, urlA));
    engine.opens.last.done.complete();
    await pumpEventQueue();
    engine.position.add(const Duration(minutes: 5));
    await pumpEventQueue();
    unawaited(controller.playEpisode(a, file));
    expect(engine.opens.last.url, file);
    expect(engine.opens.last.from, const Duration(minutes: 5));
  });

  /// As after closing the app: only what was saved is left.
  Future<void> restart() async {
    await pumpEventQueue();
    engine = FakeEpisodeEngine();
    final places = ListeningPlaceStore();
    await places.load();
    controller = EpisodeController(engine, places: places);
  }

  const minutes3 = Duration(minutes: 3);

  test('carries on where it stopped, also after the app was killed', () async {
    await start();
    engine.position.add(minutes3);
    await restart();
    await start();
    expect(engine.opens.single.from, minutes3);
    expect(controller.position.value, minutes3);
  });

  test('pausing saves the exact place', () async {
    await start();
    engine.position.add(minutes3);
    engine.position.add(minutes3 + const Duration(seconds: 4));
    await controller.pause();
    await restart();
    await start();
    expect(engine.opens.single.from, minutes3 + const Duration(seconds: 4));
  });

  test('lists the unfinished recordings, the latest last', () async {
    await start();
    engine.position.add(minutes3);
    final second = controller.playEpisode(b, urlB);
    engine.opens.last.done.complete();
    await second;
    engine.position.add(minutes3);
    expect(controller.places.value.keys, ['a', 'b']);
    engine.emit(PlayerPhase.completed);
    expect(controller.places.value, {'a': minutes3});
  });

  test('each recording has its own place', () async {
    await start();
    engine.position.add(minutes3);
    final second = controller.playEpisode(b, urlB);
    expect(engine.opens.last.from, Duration.zero);
    engine.opens.last.done.complete();
    await second;
    await start();
    expect(engine.opens.last.from, minutes3);
  });

  test('a finished recording starts from the beginning', () async {
    await start();
    engine.position.add(minutes3);
    engine.emit(PlayerPhase.completed);
    await controller.stop();
    await restart();
    await start();
    expect(engine.opens.single.from, Duration.zero);
  });

  test('left just before the end, it starts from the beginning', () async {
    await start();
    engine.position.add(const Duration(minutes: 9, seconds: 50));
    await restart();
    await start();
    expect(engine.opens.single.from, Duration.zero);
  });

  test('damaged saved places are ignored', () async {
    SharedPreferences.setMockInitialValues({ListeningPlaceStore.key: '['});
    await restart();
    await start();
    expect(status(), EpisodeStatus.playing);
  });
}
