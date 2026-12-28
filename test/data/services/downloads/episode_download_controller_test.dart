import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:radiomadhuban/data/services/downloads/download_engine.dart';
import 'package:radiomadhuban/data/services/downloads/episode_download_controller.dart';
import 'package:radiomadhuban/data/services/downloads/picture_source.dart';
import 'package:radiomadhuban/data/services/downloads/saved_episode_store.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_download.dart';
import 'package:radiomadhuban/domain/models/storage_limit.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../testing/fakes/fake_download_engine.dart';

void main() {
  // A Hindi id with a slash: neither can be a file name as it is.
  const episode = Episode(id: 'युवा/1', title: 'A', file: 'Audio/a b.M4A');
  final url = Uri.parse('https://bucket.test/a.m4a');

  late Directory directory;
  late FakeDownloadEngine engine;
  late EpisodeDownloadController controller;

  EpisodeDownloadController build() => EpisodeDownloadController(
    engine,
    directory: () async => directory,
    pictures: PictureSource(
      client: MockClient(
        (request) async => request.url.path.endsWith('.jpg')
            ? http.Response.bytes([1, 2, 3], 200)
            : http.Response('', 404),
      ),
    ),
  );

  EpisodeDownload? now() => controller.downloads.value[episode.id];

  /// Puts the finished file where the last download was told to save it.
  Future<File> writeFile() async {
    final StartedDownload started = engine.started.last;
    final file = File(
      '${directory.path}/${started.folder}/${started.fileName}',
    );
    await file.create(recursive: true);
    return file;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    directory = await Directory.systemTemp.createTemp('downloads');
    engine = FakeDownloadEngine();
    controller = build();
  });
  tearDown(() => directory.delete(recursive: true));

  Future<File> downloadAll() async {
    await controller.download(episode, url);
    final file = await writeFile();
    engine.send(episode.id, TransferPhase.done);
    await pumpEventQueue();
    return file;
  }

  test('follows a download to the file on the phone', () async {
    await controller.download(episode, url);
    expect(now()!.status, DownloadStatus.waiting);
    expect(engine.started.single.url, url);
    expect(engine.started.single.fileName, endsWith('.m4a'));
    engine.send(episode.id, TransferPhase.running, 0.5);
    expect(now()!.progress, 0.5);
    final file = await writeFile();
    engine.send(episode.id, TransferPhase.done);
    await pumpEventQueue();
    expect(now()!.status, DownloadStatus.downloaded);
    expect(now()!.file, file.uri);
  });

  test('is still downloaded after the app restarts', () async {
    final file = await downloadAll();
    controller = build();
    await controller.start();
    expect(now()!.file, file.uri);
    await controller.download(episode, url);
    expect(engine.started, hasLength(1));
  });

  test('picks up a download left unfinished last time', () async {
    engine.unfinished.add((
      id: episode.id,
      phase: TransferPhase.running,
      progress: 0.4,
    ));
    await controller.start();
    expect(now()!.progress, 0.4);
    await controller.cancel(episode);
    expect(engine.cancelled, [episode.id]);
  });

  test('cancel forgets it, whatever arrives late', () async {
    await controller.download(episode, url);
    final file = await writeFile();
    await controller.cancel(episode);
    engine.send(episode.id, TransferPhase.done);
    await pumpEventQueue();
    expect(now(), isNull);
    expect(file.existsSync(), isFalse);
    await controller.download(episode, url);
    expect(now()!.status, DownloadStatus.waiting);
  });

  test('cancel while the engine is still starting it', () async {
    final downloading = controller.download(episode, url);
    while (engine.started.isEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
    final cancelling = controller.cancel(episode);
    await downloading;
    await cancelling;
    expect(now(), isNull);
    expect(engine.cancelled, isNotEmpty);
  });

  test('a failed download can be tried again', () async {
    await controller.download(episode, url);
    engine.send(episode.id, TransferPhase.failed);
    expect(now()!.status, DownloadStatus.failed);
    await controller.download(episode, url);
    expect(engine.started, hasLength(2));
  });

  test('done with no file on the phone is a failure', () async {
    await controller.download(episode, url);
    engine.send(episode.id, TransferPhase.done);
    await pumpEventQueue();
    expect(now()!.status, DownloadStatus.failed);
  });

  test('delete removes the file, also one already gone', () async {
    final file = await downloadAll();
    await controller.delete(episode);
    expect(now(), isNull);
    expect(file.existsSync(), isFalse);

    await (await downloadAll()).delete();
    await controller.delete(episode);
    expect(now(), isNull);
  });

  test('mobile data is asked for one download at a time', () async {
    await controller.useMobileData(episode);
    expect(engine.mobileData, isEmpty);
    await controller.download(episode, url);
    engine.send(episode.id, TransferPhase.waitingForWifi);
    expect(now()!.status, DownloadStatus.waitingForWifi);
    await controller.useMobileData(episode);
    expect(engine.mobileData, [episode.id]);
  });

  /// What is left in the folder of details.
  List<String> details() {
    final folder = Directory('${directory.path}/${SavedEpisodeStore.folder}');
    return [
      if (folder.existsSync())
        for (final file in folder.listSync()) file.path,
    ];
  }

  /// Waits for [done], as the picture is written after the download starts.
  Future<void> until(bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(done(), isTrue);
  }

  final picture = Uri.parse('https://bucket.test/a.jpg');

  test('keeps the details and picture after the app restarts', () async {
    await controller.download(episode, url, artwork: picture);
    await until(() => now()?.artwork != null);
    await (await writeFile()).writeAsString('12345');
    engine.send(episode.id, TransferPhase.done);
    await until(() => now()?.status == DownloadStatus.downloaded);
    expect(now()!.sizeBytes, 5);

    controller = build();
    await controller.start();
    expect(now()!.status, DownloadStatus.downloaded);
    expect(now()!.episode!.title, 'A');
    expect(now()!.sizeBytes, 5);
    expect(await File.fromUri(now()!.artwork!).readAsBytes(), [1, 2, 3]);

    await controller.delete(episode);
    expect(details(), isEmpty);
  });

  test('a missing picture never stops the download', () async {
    await controller.download(
      episode,
      url,
      artwork: Uri.parse('https://bucket.test/none'),
    );
    await writeFile();
    engine.send(episode.id, TransferPhase.done);
    await until(() => now()?.status == DownloadStatus.downloaded);
    expect(now()!.artwork, isNull);
  });

  test('cancel leaves no details behind', () async {
    await controller.download(episode, url, artwork: picture);
    await controller.cancel(episode);
    await until(() => details().isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(details(), isEmpty);
  });

  test('at start, details stay only for what is there or on its way', () async {
    await controller.download(episode, url);
    engine.unfinished.add((
      id: episode.id,
      phase: TransferPhase.running,
      progress: 0.4,
    ));
    controller = build();
    await controller.start();
    expect(now()!.episode!.title, 'A');

    // Stopped by the system while the app was closed.
    engine.unfinished.clear();
    controller = build();
    await controller.start();
    expect(now(), isNull);
    expect(details(), isEmpty);
  });

  test('a recording kept without details is still listed', () async {
    await downloadAll();
    await Directory('${directory.path}/${SavedEpisodeStore.folder}')
        .delete(recursive: true);
    controller = build();
    await controller.start();
    expect(now()!.status, DownloadStatus.downloaded);
    expect(now()!.episode, isNull);
  });

  test('Wi-Fi only is on at first, and remembered when turned off', () async {
    await controller.download(episode, url);
    expect(engine.started.single.wifiOnly, isTrue);
    engine.send(episode.id, TransferPhase.waitingForWifi);
    await controller.setWifiOnly(false);
    // The one that was waiting goes on.
    expect(engine.mobileData, [episode.id]);

    controller = build();
    await controller.start();
    expect(controller.wifiOnly.value, isFalse);
    const other = Episode(id: 'other', title: 'B', file: 'b.mp3');
    await controller.download(other, url);
    expect(engine.started.last.wifiOnly, isFalse);
    await controller.setWifiOnly(true);
    expect(engine.mobileData, [episode.id]);
  });

  test('the storage limit counts finished and unfinished downloads', () async {
    Episode sized(String id, int megabytes) => Episode(
      id: id,
      title: id,
      file: '$id.mp3',
      sizeBytes: megabytes * 1000000,
    );
    await controller.setStorageLimit(StorageLimit.mb500);
    expect(await controller.download(sized('a', 300), url), isTrue);
    expect(await controller.download(sized('b', 201), url), isFalse);
    expect(controller.downloads.value.keys, ['a']);
    expect(await controller.download(sized('c', 200), url), isTrue);
    // Full, so not even one of unknown size.
    expect(await controller.download(episode, url), isFalse);

    engine.send('a', TransferPhase.failed);
    expect(await controller.download(episode, url), isTrue);
    await controller.setStorageLimit(StorageLimit.gb2);
    expect(await controller.download(sized('a', 300), url), isTrue);

    controller = build();
    await controller.start();
    expect(controller.storageLimit.value, StorageLimit.gb2);
  });
}
