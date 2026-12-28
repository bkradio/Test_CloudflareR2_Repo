import 'package:flutter_test/flutter_test.dart';
import 'package:radiomadhuban/domain/models/broadcast_time.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';
import 'package:radiomadhuban/domain/models/program.dart';
import 'package:radiomadhuban/domain/search/catalog_search.dart';

void main() {
  final search = CatalogSearch(
    EpisodeCatalog(
      [
        Episode(
          id: 'rain',
          title: 'Saving rain',
          file: 'a.mp3',
          programId: 'gaon',
          guest: 'Dr. Meera',
          description: 'A pit beside the hand pump.',
          broadcastAt: BroadcastTime.tryParse('2019-12-26'),
        ),
        const Episode(
          id: 'sleep',
          title: 'Sleep better',
          file: 'b.mp3',
          programId: 'mann',
          guest: 'Dr. Meera',
        ),
        const Episode(
          id: 'well',
          title: 'Who owns a well?',
          file: 'c.mp3',
          albumId: 'water',
        ),
      ],
      programs: const [
        Program(
          id: 'gaon',
          name: 'Mera Gaon Mera Anchal',
          rj: 'Asha',
          topic: 'Village life',
          group: 'Weekdays',
        ),
        Program(id: 'mann', name: 'Swasth Mann', nameHindi: 'स्वस्थ मन'),
        Program(id: 'su', name: 'Suprabhat', days: [7]),
      ],
      albums: const [
        Program(id: 'water', name: 'पानी की कहानियाँ', isAlbum: true),
      ],
    ),
    saved: const [
      Episode(id: 'old', title: 'Withdrawn rain talk', file: 'd.mp3'),
      Episode(id: 'rain', title: 'Saving rain', file: 'a.mp3'),
    ],
  );

  List<String> programs(String query) => [
    for (final hit in search.find(query).programs) hit.item.program.id,
  ];
  List<String> episodes(String query) => [
    for (final hit in search.find(query).programEpisodes) hit.item.id,
  ];

  test('every word must match somewhere, and small words are left out', () {
    expect(episodes('meera'), ['rain', 'sleep']);
    expect(episodes('MEERA sleep'), ['sleep']);
    expect(episodes('the sleep'), ['sleep']);
    expect(search.find('meera cricket').isEmpty, isTrue);
  });

  test('says where it was found, unless the row shows it anyway', () {
    SearchField? found(String query) =>
        search.find(query).programEpisodes.first.found;
    expect(found('meera'), SearchField.person);
    expect(found('pump'), SearchField.description);
    expect(found('saving'), isNull);
    expect(found('26 dec'), isNull);
  });

  test('finds by date, year, topic, RJ and day on air', () {
    expect(episodes('26 dec'), ['rain']);
    expect(episodes('2019'), ['rain']);
    expect(programs('village life'), ['gaon']);
    expect(programs('asha'), ['gaon']);
    expect(programs('sunday'), ['su']);
    expect(programs('monday'), ['gaon']);
  });

  test('English and Hindi letters find the same things', () {
    for (final query in ['water', 'paani', 'पानी']) {
      expect(search.find(query).podcasts.single.item.program.id, 'water');
    }
    expect(programs('गाँव'), ['gaon']);
    // Written with another dot above.
    expect(programs('गांव'), ['gaon']);
    expect(programs('स्वस्थ'), contains('mann'));
  });

  test('close spellings only when nothing matches', () {
    final results = search.find('suprbhat');
    expect(results.isClose, isTrue);
    expect(results.programs.single.item.program.id, 'su');
    expect(results.marks('Suprabhat'), isTrue);
    expect(search.find('suprabhat').isClose, isFalse);
    expect(search.find('xyzxyz').isEmpty, isTrue);
  });

  test('marks the words that matched', () {
    final results = search.find('water');
    expect(results.marks('पानी'), isTrue);
    expect(results.marks('कहानियाँ'), isFalse);
  });

  test('also finds what is only on the phone, once', () {
    final results = search.find('rain');
    expect(results.savedEpisodes.single.item.id, 'old');
    expect(results.programEpisodes.single.item.id, 'rain');
  });

  test('is quick with 10,000 recordings', () {
    final big = CatalogSearch(
      EpisodeCatalog([
        for (var i = 0; i < 10000; i++)
          Episode(
            id: '$i',
            title: 'Recording number$i about farming',
            file: '$i.mp3',
            description: 'Some words that many recordings share.',
          ),
      ]),
    );
    final watch = Stopwatch()..start();
    expect(big.find('kisan').programEpisodes, hasLength(10000));
    big.find('recarding nothere');
    // Far above what it needs, so a slow machine doesn't fail.
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });
}
