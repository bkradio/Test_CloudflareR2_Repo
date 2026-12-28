import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';

Map<String, Object?> entry([Map<String, Object?> more = const {}]) => {
  'id': 'a',
  'title': 'A',
  'file': 'audio/a.mp3',
  ...more,
};

EpisodeCatalog read(List<Object?> episodes) =>
    EpisodeCatalog.fromJson({'version': 1, 'episodes': episodes});

void main() {
  test('only id, title and file are needed', () {
    final episode = read([entry()]).episodes.single;
    expect(episode.title, 'A');
    expect(episode.kind, EpisodeKind.audio);
    expect(episode.duration, isNull);
    expect(episode.downloadable, isTrue);
  });

  test('every field survives saving and reading back', () {
    final json = entry({
      'kind': 'video',
      'sizeBytes': 100,
      'programId': 'p',
      'programme': 'P',
      'rj': 'R',
      'number': 7,
      'guest': 'G',
      'description': 'D',
      'broadcastAt': '2019-03-16T09:05',
      'durationSeconds': 90,
      'artwork': 'artwork/p.jpg',
      'downloadable': false,
    });
    final catalog = read([json]);
    expect(catalog.toJson()['episodes'], [json]);
    expect(
      EpisodeCatalog.fromJson(catalog.toJson()).toJson(),
      catalog.toJson(),
    );
  });

  test('broken and repeated entries are skipped, the rest kept in order', () {
    final catalog = read([
      entry({'id': 'b'}),
      'nonsense',
      entry({'title': '  '}),
      entry({'id': 'b', 'title': 'again'}),
      entry({'kind': 'hologram'}),
      entry({'id': 'c'}),
    ]);
    expect(catalog.episodes.map((e) => e.id), ['b', 'c']);
    expect(catalog.episodes.first.title, 'A');
    expect(catalog.skipped, 4);
  });

  test('a path that leaves the bucket is refused', () {
    for (final file in ['/a.mp3', 'https://x.test/a.mp3', 'audio/../a.mp3']) {
      expect(
        read([
          entry({'file': file}),
        ]).episodes,
        isEmpty,
        reason: file,
      );
    }
  });

  test('broadcast time: with a time, only a date, or the older name', () {
    String? read1(Map<String, Object?> more) =>
        read([entry(more)]).episodes.single.broadcastAt?.toJson();
    expect(read1({'broadcastAt': '2019-03-16T21:30'}), '2019-03-16T21:30');
    expect(read1({'broadcastAt': '2019-03-16'}), '2019-03-16');
    expect(read1({'date': '2019-03-16'}), '2019-03-16');
  });

  test('a broadcast time that makes no sense is left out, not the entry', () {
    for (final text in ['16-03-2019', '2019-02-31', '2019-03-16T25:00', 9]) {
      final episode = read([
        entry({'broadcastAt': text}),
      ]).episodes.single;
      expect(episode.broadcastAt, isNull, reason: '$text');
    }
  });

  test('an unclear downloadable value means no', () {
    expect(
      read([
        entry({'downloadable': 'no'}),
      ]).episodes.single.downloadable,
      isFalse,
    );
  });

  test('new top-level lists, such as albums, are ignored', () {
    final catalog = EpisodeCatalog.fromJson({
      'version': 1,
      'episodes': [entry()],
      'albums': <Object>[],
    });
    expect(catalog.episodes, hasLength(1));
  });

  test('another version or shape is refused', () {
    for (final json in [
      null,
      <Object>[],
      {'version': 1},
      {'version': 2, 'episodes': <Object>[]},
      {'episodes': <Object>[]},
    ]) {
      expect(() => EpisodeCatalog.fromJson(json), throwsFormatException);
    }
  });

  group('programs', () {
    EpisodeCatalog withPrograms(
      List<Object?> programs,
      List<Object?> episodes,
    ) => EpisodeCatalog.fromJson({
      'version': 1,
      'programs': programs,
      'episodes': episodes,
    });

    test('a recording takes from its program what it does not say', () {
      final catalog = withPrograms(
        [
          {
            'id': 'p',
            'name': 'P',
            'group': 'Weekdays',
            'rj': 'Usual',
            'broadcastTime': '09:05',
            'artwork': 'programs/p/cover.jpg',
          },
        ],
        [
          entry({'id': 'a', 'programId': 'p'}),
          entry({'id': 'b', 'programId': 'p', 'rj': 'Guest'}),
        ],
      );
      final [a, b] = catalog.byProgram().single.episodes;
      expect(a.programme, 'P');
      expect(a.rj, 'Usual');
      expect(a.artwork, 'programs/p/cover.jpg');
      expect(a.broadcastAt, isNull);
      expect(b.rj, 'Guest');
      final again = EpisodeCatalog.fromJson(catalog.toJson());
      expect(again.toJson(), catalog.toJson());
      expect(again.programs.single.group, 'Weekdays');
      expect(again.programs.single.broadcastTime!.minute, 5);
    });

    test('newest first, no date last, and an empty program still shows', () {
      final sections = withPrograms(
        [
          {'id': 'empty', 'name': 'Empty'},
          {'id': 'p', 'name': 'P'},
        ],
        [
          entry({'id': 'none', 'programId': 'p'}),
          entry({'id': 'old', 'programId': 'p', 'date': '2019-03-16'}),
          entry({'id': 'new', 'programId': 'p', 'broadcastAt': '2020-01-01'}),
          entry({'id': 'two', 'programId': 'p', 'number': 2}),
          entry({'id': 'three', 'programId': 'p', 'number': 3}),
        ],
      ).byProgram();
      expect(sections.map((s) => s.program.id), ['empty', 'p']);
      expect(sections.last.episodes.map((e) => e.id), [
        'new',
        'old',
        'three',
        'two',
        'none',
      ]);
    });

    test('albums hold their files by number, apart from the programs', () {
      final catalog = EpisodeCatalog.fromJson({
        'version': 1,
        'programs': [
          {'id': 'same', 'name': 'P'},
        ],
        'albums': [
          {'id': 'same', 'name': 'A', 'artwork': 'a.jpg', 'folder': 'Old/A'},
          {'id': 'empty', 'name': 'Empty'},
        ],
        'episodes': [
          entry({'id': 'x', 'albumId': 'same'}),
          entry({'id': 'w', 'albumId': 'same'}),
          entry({'id': '10', 'albumId': 'same', 'number': 10}),
          entry({'id': '2', 'albumId': 'same', 'number': 2}),
          entry({'id': 'both', 'albumId': 'same', 'programId': 'same'}),
          entry({'id': 'lost', 'albumId': 'gone'}),
        ],
      });
      final [album, empty] = catalog.byAlbum();
      expect(album.episodes.map((e) => e.id), ['2', '10', 'x', 'w', 'both']);
      expect(album.episodes.first.programme, 'A');
      expect(album.episodes.first.artwork, 'a.jpg');
      expect(empty.episodes, isEmpty);
      final [program, other] = catalog.byProgram();
      expect(program.episodes.single.id, 'both');
      expect(other.episodes.single.id, 'lost');
      // The same id, but two pages.
      expect(catalog.withKey(program.program.key)!.program.isAlbum, isFalse);
      expect(catalog.withKey(album.program.key)!.program.isAlbum, isTrue);
      expect(
        EpisodeCatalog.fromJson(catalog.toJson()).toJson(),
        catalog.toJson(),
      );
    });

    test('older entries are grouped by the program name they carry', () {
      final sections = withPrograms(
        [
          {'id': 'p', 'name': 'Known'},
        ],
        [
          entry({'id': 'loose', 'programId': 'gone'}),
          entry({'id': 'a', 'programme': 'known '}),
          entry({'id': 'b', 'programme': 'JPMAK'}),
          entry({'id': 'c', 'programme': 'jpmak'}),
        ],
      ).byProgram();
      expect(
        [
          for (final s in sections)
            (s.program.name, [for (final e in s.episodes) e.id].join(',')),
        ],
        [('Known', 'a'), ('JPMAK', 'b,c'), ('', 'loose')],
      );
      expect(sections.last.program.isOther, isTrue);
    });

    test('the catalogue live since December 2026 still reads', () {
      final json = File('bucket/catalog.json').readAsStringSync();
      final live = EpisodeCatalog.fromJson(jsonDecode(json)).byProgram();
      expect(live.single.program.name, 'JPMAK');
      expect(live.single.episodes.first.title, 'Matdaan Voting');
    });

    test('a broken program is skipped, its recordings are kept', () {
      final catalog = withPrograms(
        [
          {'id': 'p'},
        ],
        [
          entry({'programId': 'p'}),
        ],
      );
      expect(catalog.skipped, 1);
      expect(catalog.byProgram().single.program.isOther, isTrue);
    });
  });
}
