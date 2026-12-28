import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:radiomadhuban/data/services/episodes/saved_catalog_store.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';

void main() {
  late Directory directory;
  late SavedCatalogStore store;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('catalog');
    store = SavedCatalogStore(
      directory: () async => Directory('${directory.path}/support'),
    );
  });
  tearDown(() => directory.deleteSync(recursive: true));

  test('nothing saved yet', () async => expect(await store.load(), isNull));

  test('keeps the newest catalogue', () async {
    for (final title in ['old', 'नया']) {
      await store.save(
        EpisodeCatalog([Episode(id: 'a', title: title, file: 'audio/a.mp3')]),
      );
    }
    expect((await store.load())!.episodes.single.title, 'नया');
  });

  test('a damaged file counts as none', () async {
    await store.save(const EpisodeCatalog([]));
    File('${directory.path}/support/${SavedCatalogStore.fileName}')
        .writeAsStringSync('{"vers');
    expect(await store.load(), isNull);
  });

  test('a folder that cannot be used never throws', () async {
    final broken = SavedCatalogStore(directory: () => throw StateError('no'));
    await broken.save(const EpisodeCatalog([]));
    expect(await broken.load(), isNull);
  });
}
